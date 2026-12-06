@IsTest
private class HopeBridgeDashBoardControllerTest {

    private static Institution__c createInstitution(
        String email,
        String status,
        Date verificationDate,
        String remarks
    ) {
        Institution__c institution = new Institution__c(
            Name = 'Notification Test Institution',
            Institution_Type__c = 'Orphanage',
            Registration_Number__c = 'NOTIF-' + String.valueOf(DateTime.now().getTime()),
            Email__c = email,
            Phone__c = '9876543210',
            Verification_Status__c = status,
            Verification_Date__c = verificationDate,
            Verification_Remarks__c = remarks,
            Food_Donation_Availability__c = 'Active'
        );
        insert institution;
        return institution;
    }

    private static User currentUser() {
        return [
            SELECT Email
            FROM User
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ];
    }

    private static Donor__c createDonor(String email) {
        Donor__c donor = new Donor__c(
            Name = 'Contact Visibility Donor',
            Email__c = email,
            Phone__c = '9123456789'
        );
        insert donor;
        return donor;
    }

    private static Donation_Need__c createNeed(Id institutionId, String status) {
        Donation_Need__c need = new Donation_Need__c(
            Name = 'Test Need ' + String.valueOf(DateTime.now().getTime()),
            Institution__c = institutionId,
            Category__c = 'Food',
            Quantity__c = 20,
            Unit__c = 'Pieces',
            Urgency__c = 'High',
            Needed_By__c = Date.today().addDays(10),
            Description__c = 'Controller coverage need',
            Status__c = status
        );
        insert need;
        return need;
    }

    private static Food_Donation__c createFood(
        Id donorId,
        Id institutionId,
        String status
    ) {
        Food_Donation__c food = new Food_Donation__c(
            Name = 'Test Food ' + String.valueOf(DateTime.now().getTime()),
            Donor__c = donorId,
            Receiving_Institution__c = institutionId,
            Food_Category__c = 'Vegetarian',
            Quantity_Available__c = 5,
            Unit__c = 'Meals',
            Food_Donation_Status__c = status,
            Available_Until__c = System.now().addDays(2)
        );
        insert food;
        return food;
    }

    @IsTest
    static void verifiedNotificationsCombineAndStayIsolated() {
        User user = currentUser();
        Institution__c institution = createInstitution(
            user.Email,
            'Verified',
            Date.today(),
            null
        );
        Institution__c otherInstitution = createInstitution(
            'other-' + String.valueOf(DateTime.now().getTime()) + '@example.com',
            'Verified',
            Date.today(),
            null
        );

        Donation__c pendingDonation = new Donation__c(
            Name = 'Pending Donation',
            Institution__c = institution.Id,
            Donation_Status__c = 'Pledged'
        );
        Donation__c deliveredDonation = new Donation__c(
            Name = 'Delivered Donation',
            Institution__c = institution.Id,
            Donation_Status__c = 'Received',
            Delivery_Status__c = 'Delivered'
        );
        Donation__c unrelatedDonation = new Donation__c(
            Name = 'Unrelated Donation',
            Institution__c = otherInstitution.Id,
            Donation_Status__c = 'Pledged'
        );
        insert new List<Donation__c>{
            pendingDonation,
            deliveredDonation,
            unrelatedDonation
        };

        Food_Donation__c requestedFood = new Food_Donation__c(
            Name = 'Requested Food',
            Receiving_Institution__c = institution.Id,
            Food_Donation_Status__c = 'Requested'
        );
        insert requestedFood;

        Test.startTest();
        List<HopeBridgeDashBoardController.NotificationItem> firstResult =
            HopeBridgeDashBoardController.getInstitutionNotifications();
        List<HopeBridgeDashBoardController.NotificationItem> secondResult =
            HopeBridgeDashBoardController.getInstitutionNotifications();
        Test.stopTest();

        System.assertEquals(3, firstResult.size(), 'Only verification, pending donation, and active food notifications should appear.');
        System.assertEquals(firstResult.size(), secondResult.size(), 'Refreshes must not create duplicate notifications.');
        System.assertEquals(firstResult[0].notificationKey, secondResult[0].notificationKey);

        Set<String> keys = new Set<String>();
        Boolean foundVerification = false;
        Boolean foundDonation = false;
        Boolean foundFood = false;
        for (HopeBridgeDashBoardController.NotificationItem item : firstResult) {
            keys.add(item.notificationKey);
            if (item.category == 'Verification') foundVerification = true;
            if (item.category == 'Donation') {
                foundDonation = true;
                System.assert(item.message.contains('Pending Donation'));
            }
            if (item.category == 'Food') {
                foundFood = true;
                System.assert(item.message.contains('Requested Food'));
            }
        }
        System.assertEquals(firstResult.size(), keys.size(), 'Notification identities must be unique.');
        System.assert(foundVerification, 'Verified institutions should receive an approval notification.');
        System.assert(foundDonation, 'Non-delivered donations should be included.');
        System.assert(foundFood, 'Active food donations should be included.');
        for (Integer index = 1; index < firstResult.size(); index++) {
            System.assert(
                firstResult[index - 1].createdDate >= firstResult[index].createdDate,
                'Notifications must be sorted newest first.'
            );
        }
    }

    @IsTest
    static void rejectedNotificationIncludesRemarks() {
        User user = currentUser();
        createInstitution(user.Email, 'Rejected', Date.today(), 'Certificate is incomplete.');

        Test.startTest();
        List<HopeBridgeDashBoardController.NotificationItem> result =
            HopeBridgeDashBoardController.getInstitutionNotifications();
        Test.stopTest();

        System.assertEquals(1, result.size());
        System.assertEquals('Verification', result[0].category);
        System.assert(result[0].message.contains('Certificate is incomplete.'));
        System.assert(result[0].notificationKey.startsWith('Verification:'));
    }

    @IsTest
    static void pendingInstitutionWithNoActivityReturnsEmpty() {
        User user = currentUser();
        createInstitution(user.Email, 'Pending', null, null);

        Test.startTest();
        List<HopeBridgeDashBoardController.NotificationItem> result =
            HopeBridgeDashBoardController.getInstitutionNotifications();
        Test.stopTest();

        System.assertEquals(0, result.size(), 'Pending institutions with no activity should return an empty list.');
    }

    @IsTest
    static void foodDonationContactNumbersFollowStatusAndStayIsolated() {
        User user = currentUser();
        Institution__c institution = createInstitution(
            user.Email,
            'Verified',
            Date.today(),
            null
        );
        Donor__c donor = createDonor(user.Email);
        Food_Donation__c food = new Food_Donation__c(
            Name = 'Contact Visibility Food',
            Donor__c = donor.Id,
            Receiving_Institution__c = institution.Id,
            Food_Category__c = 'Vegetarian',
            Quantity_Available__c = 10,
            Unit__c = 'Meals',
            Food_Donation_Status__c = 'Available',
            Available_Until__c = System.now().addDays(1)
        );
        insert food;

        // The org's existing automation may advance an available food record;
        // explicitly use the terminal hidden state for the pre-visibility check.
        food.Food_Donation_Status__c = 'Cancelled';
        update food;

        List<HopeBridgeDashBoardController.FoodDonationItem> beforeAcceptance =
            HopeBridgeDashBoardController.getMyFoodDonations();
        System.assertEquals(1, beforeAcceptance.size());
        System.assertEquals(null, beforeAcceptance[0].institutionPhone);

        food.Food_Donation_Status__c = 'Accepted';
        update food;

        List<HopeBridgeDashBoardController.FoodDonationItem> afterAcceptance =
            HopeBridgeDashBoardController.getMyFoodDonations();
        System.assertEquals(institution.Phone__c, afterAcceptance[0].institutionPhone);

        List<HopeBridgeDashBoardController.FoodDonationItem> institutionView =
            HopeBridgeDashBoardController.getInstitutionFoodDonations();
        System.assertEquals(donor.Phone__c, institutionView[0].donorPhone);

        food.Food_Donation_Status__c = 'Cancelled';
        update food;
        List<HopeBridgeDashBoardController.FoodDonationItem> afterCancellation =
            HopeBridgeDashBoardController.getMyFoodDonations();
        System.assertEquals(null, afterCancellation[0].institutionPhone);
    }

    @IsTest
    static void dashboardsNeedsDonationsAndSuccessfulActions() {
        User user = currentUser();
        Institution__c institution = createInstitution(
            user.Email,
            'Verified',
            Date.today(),
            null
        );
        Donor__c donor = createDonor(user.Email);
        Donation_Need__c need = createNeed(institution.Id, 'Open');

        Donation__c received = new Donation__c(
            Name = 'Received dashboard donation',
            Donor__c = donor.Id,
            Institution__c = institution.Id,
            Donation_Type__c = 'Goods',
            Donation_Status__c = 'Received',
            Delivery_Status__c = 'Delivered',
            Quantity_Donated__c = 2,
            Donation_Date__c = Date.today()
        );
        Donation__c accepted = new Donation__c(
            Name = 'Accepted dashboard donation',
            Donor__c = donor.Id,
            Institution__c = institution.Id,
            Donation_Type__c = 'Money',
            Donation_Status__c = 'Accepted',
            Donation_Amount__c = 50,
            Donation_Date__c = Date.today()
        );
        insert new List<Donation__c>{ received, accepted };

        Test.startTest();
        HopeBridgeDashBoardController.DashboardData institutionDashboard =
            HopeBridgeDashBoardController.getInstitutionDashboard();
        List<HopeBridgeDashBoardController.NeedItem> institutionNeeds =
            HopeBridgeDashBoardController.getInstitutionNeeds();
        List<HopeBridgeDashBoardController.DonationItem> institutionDonations =
            HopeBridgeDashBoardController.getInstitutionDonations();
        List<HopeBridgeDashBoardController.NeedItem> allNeeds =
            HopeBridgeDashBoardController.getAllAvailableNeeds();
        List<HopeBridgeDashBoardController.InstitutionItem> institutions =
            HopeBridgeDashBoardController.getVerifiedInstitutions();
        HopeBridgeDashBoardController.DashboardData donorDashboard =
            HopeBridgeDashBoardController.getDonorDashboard();
        List<HopeBridgeDashBoardController.MyDonationItem> myDonations =
            HopeBridgeDashBoardController.getMyDonations();
        List<HopeBridgeDashBoardController.FoodDonationItem> myFoodDonations =
            HopeBridgeDashBoardController.getMyFoodDonations();
        List<HopeBridgeDashBoardController.NotificationItem> donorNotifications =
            HopeBridgeDashBoardController.getDonorNotifications();
        HopeBridgeDashBoardController.DonationRequest goodsRequest =
            new HopeBridgeDashBoardController.DonationRequest();
        goodsRequest.needId = need.Id;
        goodsRequest.donationType = 'Goods';
        goodsRequest.quantity = 2;
        Id submittedGoodsId = HopeBridgeDashBoardController.submitDonation(
            goodsRequest
        );
        Test.stopTest();

        System.assertEquals(institution.Id, institutionDashboard.institutionId);
        System.assertEquals('Verified', institutionDashboard.verificationStatus);
        System.assertEquals(1, institutionDashboard.activeNeeds);
        System.assertEquals(2, institutionDashboard.donationsReceived);
        System.assertEquals(1, institutionDashboard.pendingDonations);
        System.assertEquals(1, institutionNeeds.size());
        System.assert(institutionDonations.size() >= 2);
        System.assertEquals(1, allNeeds.size());
        System.assert(institutions.size() >= 1);
        System.assertEquals(2, donorDashboard.totalDonations);
        System.assertEquals(1, donorDashboard.acknowledgedDonations);
        System.assertEquals(1, donorDashboard.deliveredDonations);
        System.assertEquals(2, myDonations.size());
        System.assertEquals(0, myFoodDonations.size());
        System.assertEquals(2, donorNotifications.size());
        System.assertNotEquals(null, submittedGoodsId);

        HopeBridgeDashBoardController.NeedRequest newNeed =
            new HopeBridgeDashBoardController.NeedRequest();
        newNeed.name = 'Created Through Controller';
        newNeed.category = 'Groceries';
        newNeed.quantity = 4;
        newNeed.unit = 'Boxes';
        newNeed.urgency = 'Medium';
        newNeed.neededBy = Date.today().addDays(5);
        newNeed.description = 'Created branch';
        Id createdNeedId = HopeBridgeDashBoardController.createDonationNeed(newNeed);

        HopeBridgeDashBoardController.NeedRequest updateRequest =
            new HopeBridgeDashBoardController.NeedRequest();
        updateRequest.needId = createdNeedId;
        updateRequest.quantity = 8;
        updateRequest.status = 'Partially Fulfilled';
        updateRequest.description = 'Updated branch';
        updateRequest.neededBy = Date.today().addDays(7);
        HopeBridgeDashBoardController.updateDonationNeed(updateRequest);
        HopeBridgeDashBoardController.closeDonationNeed(createdNeedId);

        HopeBridgeDashBoardController.InstitutionProfileRequest profile =
            new HopeBridgeDashBoardController.InstitutionProfileRequest();
        profile.phone = '9000000000';
        profile.description = 'Updated profile';
        profile.activeHoursStart = '08:00:00.000Z';
        profile.activeHoursEnd = '18:30';
        HopeBridgeDashBoardController.updateInstitutionProfile(profile);

        HopeBridgeDashBoardController.updateDonationStatus(
            accepted.Id,
            'Acknowledged',
            null
        );
        HopeBridgeDashBoardController.updateDonationStatus(
            accepted.Id,
            'Delivered',
            'Delivered'
        );

        Food_Donation__c collectedFood = createFood(
            donor.Id,
            institution.Id,
            'Accepted'
        );
        HopeBridgeDashBoardController.updateFoodDonationStatus(
            collectedFood.Id,
            'Collected'
        );
        Food_Donation__c cancelledFood = createFood(
            donor.Id,
            institution.Id,
            'Requested'
        );
        HopeBridgeDashBoardController.updateFoodDonationStatus(
            cancelledFood.Id,
            'Cancelled'
        );
    }

    @IsTest
    static void donorCancellationAndFoodSubmissionBranches() {
        User user = currentUser();
        Institution__c institution = createInstitution(
            user.Email,
            'Verified',
            Date.today(),
            null
        );
        Donor__c donor = createDonor(user.Email);
        Donation_Need__c need = createNeed(institution.Id, 'Open');

        HopeBridgeDashBoardController.DonationRequest moneyRequest =
            new HopeBridgeDashBoardController.DonationRequest();
        moneyRequest.needId = need.Id;
        moneyRequest.donationType = 'Money';
        moneyRequest.amount = 25;
        moneyRequest.paymentMethod = 'UPI';
        Id moneyId = HopeBridgeDashBoardController.submitDonation(moneyRequest);
        HopeBridgeDashBoardController.cancelDonation(moneyId);

        HopeBridgeDashBoardController.FoodDonationRequest foodRequest =
            new HopeBridgeDashBoardController.FoodDonationRequest();
        foodRequest.institutionId = institution.Id;
        foodRequest.name = 'Submitted Food';
        foodRequest.category = 'Vegetarian';
        foodRequest.quantity = 3;
        foodRequest.unit = 'Meals';
        foodRequest.availableUntil = System.now().addDays(2);
        foodRequest.contactPhone = donor.Phone__c;
        Id foodId = HopeBridgeDashBoardController.submitFoodDonation(foodRequest);
        HopeBridgeDashBoardController.cancelFoodDonation(foodId);

        Donation__c cancelledDonation = [
            SELECT Donation_Status__c
            FROM Donation__c
            WHERE Id = :moneyId
        ];
        Food_Donation__c cancelledFood = [
            SELECT Food_Donation_Status__c, Pickup_Address__c
            FROM Food_Donation__c
            WHERE Id = :foodId
        ];
        System.assertEquals('Cancelled', cancelledDonation.Donation_Status__c);
        System.assertEquals('Cancelled', cancelledFood.Food_Donation_Status__c);
        System.assertEquals(
            'Self Drop-off at Institution',
            cancelledFood.Pickup_Address__c
        );
    }

    @IsTest
    static void invalidRequestsAndVerificationGatesAreHandled() {
        User user = currentUser();
        Institution__c pendingInstitution = createInstitution(
            user.Email,
            'Pending',
            null,
            null
        );
        Donor__c donor = createDonor(user.Email);
        Donation_Need__c need = createNeed(pendingInstitution.Id, 'Open');

        HopeBridgeDashBoardController.NeedRequest emptyNeed =
            new HopeBridgeDashBoardController.NeedRequest();
        try {
            HopeBridgeDashBoardController.createDonationNeed(emptyNeed);
            System.assert(false, 'Unverified institutions cannot create needs.');
        } catch (AuraHandledException error) {
            System.assertNotEquals(null, error);
        }

        try {
            HopeBridgeDashBoardController.createDonationNeed(null);
            System.assert(false, 'Missing need data should fail.');
        } catch (AuraHandledException error) {
            System.assertNotEquals(null, error);
        }

        HopeBridgeDashBoardController.DonationRequest invalidDonation =
            new HopeBridgeDashBoardController.DonationRequest();
        try {
            HopeBridgeDashBoardController.submitDonation(invalidDonation);
            System.assert(false, 'Missing donation need should fail.');
        } catch (AuraHandledException error) {
            System.assertNotEquals(null, error);
        }

        invalidDonation.needId = need.Id;
        invalidDonation.donationType = 'Unsupported';
        try {
            HopeBridgeDashBoardController.submitDonation(invalidDonation);
            System.assert(false, 'Unsupported donation type should fail.');
        } catch (AuraHandledException error) {
            System.assertNotEquals(null, error);
        }

        HopeBridgeDashBoardController.FoodDonationRequest invalidFood =
            new HopeBridgeDashBoardController.FoodDonationRequest();
        invalidFood.institutionId = pendingInstitution.Id;
        invalidFood.name = 'Invalid Food';
        invalidFood.category = 'Vegetarian';
        invalidFood.quantity = 1;
        invalidFood.unit = 'Meals';
        invalidFood.availableUntil = System.now().addDays(1);
        try {
            HopeBridgeDashBoardController.submitFoodDonation(invalidFood);
            System.assert(false, 'Unverified institutions cannot receive food.');
        } catch (AuraHandledException error) {
            System.assertNotEquals(null, error);
        }

        try {
            HopeBridgeDashBoardController.cancelDonation(null);
            System.assert(false, 'A missing donation id should fail.');
        } catch (AuraHandledException error) {
            System.assertNotEquals(null, error);
        }

        try {
            HopeBridgeDashBoardController.cancelFoodDonation(null);
            System.assert(false, 'A missing food donation id should fail.');
        } catch (AuraHandledException error) {
            System.assertNotEquals(null, error);
        }
    }
}
