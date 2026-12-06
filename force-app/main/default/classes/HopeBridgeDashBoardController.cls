public with sharing class HopeBridgeDashBoardController {

    public class DashboardData {
        @AuraEnabled public String donorName { get; set; }
        @AuraEnabled public Integer totalDonations { get; set; }
        @AuraEnabled public Integer activePledges { get; set; }
        @AuraEnabled public Integer deliveredDonations { get; set; }
        @AuraEnabled public Integer acknowledgedDonations { get; set; }
        @AuraEnabled public List<DonationItem> recentActivity { get; set; }
        @AuraEnabled public List<NeedItem> availableNeeds { get; set; }
        @AuraEnabled public String institutionName { get; set; }
        @AuraEnabled public Integer activeNeeds { get; set; }
        @AuraEnabled public Integer donationsReceived { get; set; }
        @AuraEnabled public Integer pendingDonations { get; set; }
        @AuraEnabled public Integer fulfilledNeeds { get; set; }
        @AuraEnabled public Id institutionId { get; set; }
        @AuraEnabled public String verificationStatus { get; set; }
        @AuraEnabled public String institutionType { get; set; }
        @AuraEnabled public String registrationNumber { get; set; }
        @AuraEnabled public String address { get; set; }
        @AuraEnabled public String city { get; set; }
        @AuraEnabled public String state { get; set; }
        @AuraEnabled public String phone { get; set; }
        @AuraEnabled public String description { get; set; }
        @AuraEnabled public String foodDonationAvailability { get; set; }
        @AuraEnabled public String activeHoursStart { get; set; }
        @AuraEnabled public String activeHoursEnd { get; set; }
        @AuraEnabled public List<DonationItem> recentInstitutionDonations { get; set; }
        @AuraEnabled public List<NeedItem> institutionNeeds { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static List<NeedItem> getAllAvailableNeeds() {
        List<NeedItem> results = new List<NeedItem>();

        for (Donation_Need__c need : [
            SELECT Id, Name, Category__c, Description__c,
                   Remaining_Quantity__c, Urgency__c, Unit__c, Status__c,
                   Needed_By__c, Institution__r.Name
            FROM Donation_Need__c
            WHERE Remaining_Quantity__c > 0
            AND Status__c IN ('Open', 'Partially Fulfilled')
            AND Institution__r.Verification_Status__c = 'Verified'
            AND (Needed_By__c = NULL OR Needed_By__c >= TODAY)
            WITH USER_MODE
            ORDER BY Needed_By__c ASC NULLS LAST
            LIMIT 200
        ]) {
            NeedItem item = new NeedItem();
            item.recordId = need.Id;
            item.name = need.Name;
            item.category = need.Category__c;
            item.description = need.Description__c;
            item.remainingQuantity = need.Remaining_Quantity__c;
            item.urgency = need.Urgency__c;
            item.neededBy = need.Needed_By__c;
            item.unit = need.Unit__c;
            item.status = need.Status__c;
            item.institutionName = need.Institution__r != null
                ? need.Institution__r.Name
                : 'Institution';

            results.add(item);
        }

        return results;
    }

    @AuraEnabled(cacheable=true)
    public static DashboardData getInstitutionDashboard() {
        User currentUser = [
            SELECT Email, Contact.AccountId
            FROM User
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ];

        List<Institution__c> institutions = [
            SELECT Id, Name, Institution_Type__c, Registration_Number__c,
                   Verification_Status__c, Verification_Date__c,
                   Verification_Remarks__c, LastModifiedDate,
                   Address__c, City__c, State__c,
                   Phone__c, Description__c, Food_Donation_Availability__c,
                   Active_Hours_Start__c, Active_Hours_End__c
            FROM Institution__c
            WHERE Email__c = :currentUser.Email
            LIMIT 1
        ];

        if (institutions.isEmpty() && currentUser.Contact != null && currentUser.Contact.AccountId != null) {
            institutions = [
                SELECT Id, Name, Institution_Type__c, Registration_Number__c,
                       Verification_Status__c, Verification_Date__c,
                       Verification_Remarks__c, LastModifiedDate,
                       Address__c, City__c, State__c,
                       Phone__c, Description__c, Food_Donation_Availability__c,
                       Active_Hours_Start__c, Active_Hours_End__c
                FROM Institution__c
                WHERE Account__c = :currentUser.Contact.AccountId
                LIMIT 1
            ];
        }

        if (institutions.isEmpty()) {
            throw new AuraHandledException(
                'No institution profile was found for this account.'
            );
        }

        Id institutionId = institutions[0].Id;

        DashboardData result = new DashboardData();
        result.institutionName = institutions[0].Name;
        result.institutionId = institutions[0].Id;
        result.verificationStatus = institutions[0].Verification_Status__c;
        result.institutionType = institutions[0].Institution_Type__c;
        result.registrationNumber = institutions[0].Registration_Number__c;
        result.address = institutions[0].Address__c;
        result.city = institutions[0].City__c;
        result.state = institutions[0].State__c;
        result.phone = institutions[0].Phone__c;
        result.description = institutions[0].Description__c;
        result.foodDonationAvailability = institutions[0].Food_Donation_Availability__c;
        result.activeHoursStart = serializeTimeValue(institutions[0].Active_Hours_Start__c);
        result.activeHoursEnd = serializeTimeValue(institutions[0].Active_Hours_End__c);
        result.recentInstitutionDonations = new List<DonationItem>();
        result.institutionNeeds = new List<NeedItem>();

        result.activeNeeds = [
            SELECT COUNT()
            FROM Donation_Need__c
            WHERE Institution__c = :institutionId
            AND Remaining_Quantity__c > 0
        ];

        result.fulfilledNeeds = [
            SELECT COUNT()
            FROM Donation_Need__c
            WHERE Institution__c = :institutionId
            AND Remaining_Quantity__c <= 0
        ];

        result.donationsReceived = [
            SELECT COUNT()
            FROM Donation__c
            WHERE Institution__c = :institutionId
        ];

        result.pendingDonations = [
            SELECT COUNT()
            FROM Donation__c
            WHERE Institution__c = :institutionId
            AND Donation_Status__c IN ('Pledged', 'Accepted')
        ];

        for (Donation__c donation : [
            SELECT Id, Name, Donation_Status__c,
                   Donation_Type__c, Donation_Amount__c,
                   Donation_Date__c, Donor_Name__c
            FROM Donation__c
            WHERE Institution__c = :institutionId
            ORDER BY CreatedDate DESC
            LIMIT 5
        ]) {
            DonationItem item = new DonationItem();
            item.recordId = donation.Id;
            item.name = donation.Name;
            item.status = donation.Donation_Status__c;
            item.donationType = donation.Donation_Type__c;
            item.amount = donation.Donation_Amount__c;
            item.donationDate = donation.Donation_Date__c;
            item.institutionName = donation.Donor_Name__c;
            result.recentInstitutionDonations.add(item);
        }

        for (Donation_Need__c need : [
            SELECT Id, Name, Category__c, Description__c,
                   Remaining_Quantity__c, Urgency__c,
                   Needed_By__c
            FROM Donation_Need__c
            WHERE Institution__c = :institutionId
            ORDER BY CreatedDate DESC
            LIMIT 5
        ]) {
            NeedItem item = new NeedItem();
            item.recordId = need.Id;
            item.name = need.Name;
            item.category = need.Category__c;
            item.description = need.Description__c;
            item.remainingQuantity = need.Remaining_Quantity__c;
            item.urgency = need.Urgency__c;
            item.neededBy = need.Needed_By__c;
            item.institutionName = institutions[0].Name;
            result.institutionNeeds.add(item);
        }

        return result;
    }

    private static Institution__c getAuthenticatedInstitution() {
        User currentUser = [
            SELECT Email, Contact.AccountId
            FROM User
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ];

        List<Institution__c> institutions = [
            SELECT Id, Name, Institution_Type__c, Registration_Number__c,
                   Verification_Status__c, Verification_Date__c,
                   Verification_Remarks__c, LastModifiedDate,
                   Address__c, City__c, State__c,
                   Phone__c, Description__c, Food_Donation_Availability__c,
                   Active_Hours_Start__c, Active_Hours_End__c
            FROM Institution__c
            WHERE Email__c = :currentUser.Email
            LIMIT 1
        ];

        if (institutions.isEmpty() && currentUser.Contact != null &&
            currentUser.Contact.AccountId != null) {
            institutions = [
                SELECT Id, Name, Institution_Type__c, Registration_Number__c,
                       Verification_Status__c, Verification_Date__c,
                       Verification_Remarks__c, LastModifiedDate,
                       Address__c, City__c, State__c,
                       Phone__c, Description__c, Food_Donation_Availability__c,
                       Active_Hours_Start__c, Active_Hours_End__c
                FROM Institution__c
                WHERE Account__c = :currentUser.Contact.AccountId
                LIMIT 1
            ];
        }

        if (institutions.isEmpty()) {
            throw new AuraHandledException('Institution profile not found.');
        }
        return institutions[0];
    }

    private static NeedItem toNeedItem(Donation_Need__c need) {
        NeedItem item = new NeedItem();
        item.recordId = need.Id;
        item.name = need.Name;
        item.category = need.Category__c;
        item.description = need.Description__c;
        item.quantity = need.Quantity__c;
        item.remainingQuantity = need.Remaining_Quantity__c;
        item.urgency = need.Urgency__c;
        item.neededBy = need.Needed_By__c;
        item.unit = need.Unit__c;
        item.status = need.Status__c;
        item.institutionName = 'Institution';
        return item;
    }

    public class NeedRequest {
        @AuraEnabled public Id needId { get; set; }
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String category { get; set; }
        @AuraEnabled public Decimal quantity { get; set; }
        @AuraEnabled public String unit { get; set; }
        @AuraEnabled public String urgency { get; set; }
        @AuraEnabled public Date neededBy { get; set; }
        @AuraEnabled public String description { get; set; }
        @AuraEnabled public String status { get; set; }
    }

    public class InstitutionProfileRequest {
        @AuraEnabled public String phone { get; set; }
        @AuraEnabled public String description { get; set; }
        @AuraEnabled public String foodDonationAvailability { get; set; }
        @AuraEnabled public String activeHoursStart { get; set; }
        @AuraEnabled public String activeHoursEnd { get; set; }
    }

    private static Time parseTimeString(String timeVal) {
        if (String.isBlank(timeVal)) {
            return null;
        }
        String normalized = timeVal.trim();
        if (normalized.endsWith('Z')) {
            normalized = normalized.substring(0, normalized.length() - 1);
        }
        Integer millisecondsIndex = normalized.indexOf('.');
        if (millisecondsIndex >= 0) {
            normalized = normalized.substring(0, millisecondsIndex);
        }
        List<String> parts = normalized.split(':');
        Integer hours = Integer.valueOf(parts[0]);
        Integer minutes = parts.size() > 1 ? Integer.valueOf(parts[1]) : 0;
        return Time.newInstance(hours, minutes, 0, 0);
    }

    private static String serializeTimeValue(Time timeValue) {
        return timeValue == null ? null : String.valueOf(timeValue);
    }

    @AuraEnabled(cacheable=true)
    public static List<NeedItem> getInstitutionNeeds() {
        Institution__c institution = getAuthenticatedInstitution();
        List<NeedItem> results = new List<NeedItem>();
        for (Donation_Need__c need : [
            SELECT Id, Name, Category__c, Description__c,
                   Quantity__c, Remaining_Quantity__c, Urgency__c, Unit__c,
                   Needed_By__c, Status__c
            FROM Donation_Need__c
            WHERE Institution__c = :institution.Id
            ORDER BY CreatedDate DESC
            LIMIT 200
        ]) {
            NeedItem item = toNeedItem(need);
            item.institutionName = institution.Name;
            results.add(item);
        }
        return results;
    }

    @AuraEnabled
    public static Id createDonationNeed(NeedRequest request) {
        try {
            Institution__c institution = getAuthenticatedInstitution();
            if (institution.Verification_Status__c != 'Verified') {
                throw new AuraHandledException(
                    'Your institution must be verified before publishing needs.'
                );
            }
            if (request == null || String.isBlank(request.name) ||
                String.isBlank(request.category) || request.quantity == null ||
                request.quantity <= 0 || String.isBlank(request.unit) ||
                String.isBlank(request.urgency)) {
                throw new AuraHandledException('Complete all required need fields.');
            }

            Donation_Need__c need = new Donation_Need__c(
                Name = request.name.trim(),
                Institution__c = institution.Id,
                Category__c = request.category,
                Quantity__c = request.quantity,
                Unit__c = request.unit,
                Urgency__c = request.urgency,
                Needed_By__c = request.neededBy,
                Description__c = request.description,
                Status__c = 'Open'
            );
            insert need;
            return need.Id;
        } catch (AuraHandledException error) {
            throw error;
        } catch (Exception error) {
            throw new AuraHandledException(
                'Unable to publish the need: ' + error.getMessage()
            );
        }
    }

    @AuraEnabled
    public static void updateDonationNeed(NeedRequest request) {
        try {
            Institution__c institution = getAuthenticatedInstitution();
            if (request == null || request.needId == null) {
                throw new AuraHandledException('Select a need to update.');
            }
            Donation_Need__c need = [
                SELECT Id, Quantity__c, Status__c, Description__c, Needed_By__c
                FROM Donation_Need__c
                WHERE Id = :request.needId
                AND Institution__c = :institution.Id
                LIMIT 1
                FOR UPDATE
            ];
            if (request.quantity != null) {
                if (request.quantity <= 0) {
                    throw new AuraHandledException('Quantity must be greater than zero.');
                }
                need.Quantity__c = request.quantity;
            }
            if (String.isNotBlank(request.status)) {
                need.Status__c = request.status;
            }
            if (request.description != null) {
                need.Description__c = request.description;
            }
            if (request.neededBy != null) {
                need.Needed_By__c = request.neededBy;
            }
            update need;
        } catch (AuraHandledException error) {
            throw error;
        } catch (Exception error) {
            throw new AuraHandledException(
                'Unable to update the need: ' + error.getMessage()
            );
        }
    }

    @AuraEnabled
    public static void closeDonationNeed(Id needId) {
        NeedRequest request = new NeedRequest();
        request.needId = needId;
        request.status = 'Closed';
        updateDonationNeed(request);
    }

    @AuraEnabled(cacheable=true)
    public static List<DonationItem> getInstitutionDonations() {
        Institution__c institution = getAuthenticatedInstitution();
        List<DonationItem> results = new List<DonationItem>();
        for (Donation__c donation : [
            SELECT Id, Name, Donation_Status__c, Delivery_Status__c,
                   Donation_Type__c, Donation_Amount__c, Donation_Date__c,
                   Donor_Name__c, Quantity_Donated__c, Payment_Method__c,
                   Description__c
            FROM Donation__c
            WHERE Institution__c = :institution.Id
            ORDER BY CreatedDate DESC
            LIMIT 200
        ]) {
            DonationItem item = new DonationItem();
            item.recordId = donation.Id;
            item.name = donation.Name;
            item.status = donation.Donation_Status__c;
            item.deliveryStatus = donation.Delivery_Status__c;
            item.institutionName = donation.Donor_Name__c;
            item.donationType = donation.Donation_Type__c;
            item.amount = donation.Donation_Amount__c;
            item.donationDate = donation.Donation_Date__c;
            results.add(item);
        }
        return results;
    }

    @AuraEnabled
    public static void updateDonationStatus(
        Id donationId, String donationStatus, String deliveryStatus
    ) {
        try {
            Institution__c institution = getAuthenticatedInstitution();
            if (institution.Verification_Status__c != 'Verified') {
                throw new AuraHandledException(
                    'Your institution must be verified before receiving donations.'
                );
            }
            Donation__c donation = [
                SELECT Id, Donation_Status__c, Delivery_Status__c
                FROM Donation__c
                WHERE Id = :donationId
                AND Institution__c = :institution.Id
                LIMIT 1
                FOR UPDATE
            ];
            if (donationStatus == 'Acknowledged') {
                donationStatus = 'Accepted';
            } else if (donationStatus == 'Delivered') {
                donationStatus = 'Received';
            }
            if (String.isNotBlank(donationStatus)) {
                donation.Donation_Status__c = donationStatus;
            }
            if (String.isNotBlank(deliveryStatus)) {
                donation.Delivery_Status__c = deliveryStatus;
            }
            update donation;
        } catch (Exception error) {
            if (error instanceof AuraHandledException) {
                throw (AuraHandledException) error;
            }
            throw new AuraHandledException(
                'Unable to update the donation: ' + error.getMessage()
            );
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<FoodDonationItem> getInstitutionFoodDonations() {
        Institution__c institution = getAuthenticatedInstitution();
        List<FoodDonationItem> results = new List<FoodDonationItem>();
        for (Food_Donation__c donation : [
            SELECT Id, Name, Food_Category__c, Quantity_Available__c, Unit__c,
                   Food_Donation_Status__c, Available_Until__c,
                   Pickup_Address__c, Food_Description__c, Donor_Name__c,
                   Donor_Contact_Number__c
            FROM Food_Donation__c
            WHERE Receiving_Institution__c = :institution.Id
            ORDER BY CreatedDate DESC
            LIMIT 200
        ]) {
            FoodDonationItem item = new FoodDonationItem();
            item.recordId = donation.Id;
            item.name = donation.Name;
            item.category = donation.Food_Category__c;
            item.quantity = donation.Quantity_Available__c;
            item.unit = donation.Unit__c;
            item.institutionName = donation.Donor_Name__c;
            item.status = donation.Food_Donation_Status__c;
            item.availableUntil = donation.Available_Until__c;
            item.pickupAddress = donation.Pickup_Address__c;
            item.description = donation.Food_Description__c;
            item.donorPhone = donation.Donor_Contact_Number__c;
            results.add(item);
        }
        return results;
    }

    @AuraEnabled
    public static void updateFoodDonationStatus(Id donationId, String status) {
        try {
            Institution__c institution = getAuthenticatedInstitution();
            if (institution.Verification_Status__c != 'Verified') {
                throw new AuraHandledException(
                    'Your institution must be verified before receiving food donations.'
                );
            }
            Food_Donation__c donation = [
                SELECT Id, Food_Donation_Status__c
                FROM Food_Donation__c
                WHERE Id = :donationId
                AND Receiving_Institution__c = :institution.Id
                LIMIT 1
                FOR UPDATE
            ];
            if (status != 'Collected' && status != 'Cancelled') {
                throw new AuraHandledException('Choose a valid food pickup status.');
            }
            donation.Food_Donation_Status__c = status;
            update donation;
        } catch (AuraHandledException error) {
            throw error;
        } catch (Exception error) {
            throw new AuraHandledException(
                'Unable to update the food pickup: ' + error.getMessage()
            );
        }
    }

    @AuraEnabled
    public static void updateInstitutionProfile(InstitutionProfileRequest request) {
        try {
            Institution__c institution = getAuthenticatedInstitution();
            if (request == null) {
                throw new AuraHandledException('Profile details are missing.');
            }
            Institution__c institutionToUpdate = new Institution__c(
                Id = institution.Id,
                Phone__c = request.phone,
                Active_Hours_Start__c = parseTimeString(request.activeHoursStart),
                Active_Hours_End__c = parseTimeString(request.activeHoursEnd),
                Description__c = request.description
            );
            update institutionToUpdate;
        } catch (AuraHandledException error) {
            throw error;
        } catch (Exception error) {
            throw new AuraHandledException(
                'Unable to update the institution profile: ' + error.getMessage()
            );
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<NotificationItem> getInstitutionNotifications() {
        Institution__c institution = getAuthenticatedInstitution();
        List<NotificationItem> results = new List<NotificationItem>();

        if (institution.Verification_Status__c == 'Verified' ||
            institution.Verification_Status__c == 'Rejected') {
            NotificationItem verification = new NotificationItem();
            String verificationDateKey = institution.Verification_Date__c == null
                ? String.valueOf(institution.LastModifiedDate)
                : String.valueOf(institution.Verification_Date__c);
            verification.notificationKey = 'Verification:' + institution.Id + ':' +
                institution.Verification_Status__c + ':' + verificationDateKey;
            verification.recordId = institution.Id;
            verification.createdDate = institution.Verification_Date__c == null
                ? institution.LastModifiedDate
                : Datetime.newInstance(
                    institution.Verification_Date__c,
                    Time.newInstance(0, 0, 0, 0)
                );
            verification.category = 'Verification';
            verification.isRead = false;

            if (institution.Verification_Status__c == 'Verified') {
                verification.title = 'Institution verification approved';
                verification.message = 'Your institution has been verified and can now publish needs and receive donations.';
            } else {
                verification.title = 'Institution verification rejected';
                verification.message = 'Your institution verification was rejected.';
                if (String.isNotBlank(institution.Verification_Remarks__c)) {
                    verification.message += ' Remarks: ' + institution.Verification_Remarks__c;
                }
            }
            addInstitutionNotification(results, verification);
        }

        for (Donation__c donation : [
            SELECT Id, Name, Donation_Status__c, Delivery_Status__c,
                   LastModifiedDate
            FROM Donation__c
            WHERE Institution__c = :institution.Id
            AND (Donation_Status__c = NULL OR Donation_Status__c NOT IN ('Received', 'Delivered'))
            AND (Delivery_Status__c = NULL OR Delivery_Status__c != 'Delivered')
            ORDER BY LastModifiedDate DESC
            LIMIT 200
        ]) {
            NotificationItem item = new NotificationItem();
            item.notificationKey = 'Donation:' + donation.Id + ':' +
                String.valueOf(donation.LastModifiedDate);
            item.recordId = donation.Id;
            item.title = 'Donation update';
            item.message = donation.Name + ': ' +
                (String.isBlank(donation.Delivery_Status__c)
                    ? donation.Donation_Status__c
                    : donation.Delivery_Status__c);
            item.createdDate = donation.LastModifiedDate;
            item.category = 'Donation';
            item.isRead = false;
            addInstitutionNotification(results, item);
        }

        for (Food_Donation__c donation : [
            SELECT Id, Name, Food_Donation_Status__c, LastModifiedDate
            FROM Food_Donation__c
            WHERE Receiving_Institution__c = :institution.Id
            AND Food_Donation_Status__c IN ('Available', 'Requested', 'Accepted')
            ORDER BY LastModifiedDate DESC
            LIMIT 200
        ]) {
            NotificationItem item = new NotificationItem();
            item.notificationKey = 'Food:' + donation.Id + ':' +
                String.valueOf(donation.LastModifiedDate);
            item.recordId = donation.Id;
            item.title = 'Food donation update';
            item.message = donation.Name + ': ' + donation.Food_Donation_Status__c;
            item.createdDate = donation.LastModifiedDate;
            item.category = 'Food';
            item.isRead = false;
            addInstitutionNotification(results, item);
        }

        return results;
    }

    private static void addInstitutionNotification(
        List<NotificationItem> results,
        NotificationItem item
    ) {
        for (Integer index = 0; index < results.size(); index++) {
            if (item.createdDate > results[index].createdDate) {
                results.add(index, item);
                return;
            }
        }
        results.add(item);
    }

    public class DonationItem {
        @AuraEnabled public Id recordId { get; set; }
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public String deliveryStatus { get; set; }
        @AuraEnabled public String institutionName { get; set; }
        @AuraEnabled public String donationType { get; set; }
        @AuraEnabled public Decimal amount { get; set; }
        @AuraEnabled public Date donationDate { get; set; }
    }

    public class NeedItem {
        @AuraEnabled public Id recordId { get; set; }
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String category { get; set; }
        @AuraEnabled public String description { get; set; }
        @AuraEnabled public String institutionName { get; set; }
        @AuraEnabled public Decimal remainingQuantity { get; set; }
        @AuraEnabled public Decimal quantity { get; set; }
        @AuraEnabled public String urgency { get; set; }
        @AuraEnabled public Date neededBy { get; set; }
        @AuraEnabled public String unit { get; set; }
        @AuraEnabled public String status { get; set; }
    }

    public class InstitutionItem {
        @AuraEnabled public Id recordId { get; set; }
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String institutionType { get; set; }
        @AuraEnabled public String address { get; set; }
        @AuraEnabled public String city { get; set; }
        @AuraEnabled public String state { get; set; }
        @AuraEnabled public String description { get; set; }
        @AuraEnabled public String verificationStatus { get; set; }
        @AuraEnabled public String foodAvailability { get; set; }
        @AuraEnabled public Decimal activeNeeds { get; set; }
        @AuraEnabled public Time activeHoursStart { get; set; }
        @AuraEnabled public Time activeHoursEnd { get; set; }
    }

    public class MyDonationItem {
        @AuraEnabled public Id recordId { get; set; }
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String donationType { get; set; }
        @AuraEnabled public String institutionName { get; set; }
        @AuraEnabled public Date donationDate { get; set; }
        @AuraEnabled public Decimal quantity { get; set; }
        @AuraEnabled public Decimal amount { get; set; }
        @AuraEnabled public String donationStatus { get; set; }
        @AuraEnabled public String deliveryStatus { get; set; }
        @AuraEnabled public String paymentMethod { get; set; }
        @AuraEnabled public String description { get; set; }
        @AuraEnabled public Boolean canCancel { get; set; }
    }

    public class FoodDonationItem {
        @AuraEnabled public Id recordId { get; set; }
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String category { get; set; }
        @AuraEnabled public Decimal quantity { get; set; }
        @AuraEnabled public String unit { get; set; }
        @AuraEnabled public String institutionName { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Datetime availableUntil { get; set; }
        @AuraEnabled public String pickupAddress { get; set; }
        @AuraEnabled public String description { get; set; }
        @AuraEnabled public String donorPhone { get; set; }
        @AuraEnabled public String institutionPhone { get; set; }
        @AuraEnabled public Boolean canCancel { get; set; }
    }

    public class NotificationItem {
        @AuraEnabled public Id recordId { get; set; }
        @AuraEnabled public String notificationKey { get; set; }
        @AuraEnabled public String title { get; set; }
        @AuraEnabled public String message { get; set; }
        @AuraEnabled public Datetime createdDate { get; set; }
        @AuraEnabled public String category { get; set; }
        @AuraEnabled public Boolean isRead { get; set; }
    }

    public class FoodDonationRequest {
        @AuraEnabled public Id institutionId { get; set; }
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String category { get; set; }
        @AuraEnabled public Decimal quantity { get; set; }
        @AuraEnabled public String unit { get; set; }
@AuraEnabled public String pickupAddress { get; set; }
@AuraEnabled public Datetime availableUntil { get; set; }
@AuraEnabled public String contactPhone { get; set; }
@AuraEnabled public String description { get; set; }
}
private static Donor__c getAuthenticatedDonor() {
User currentUser = [
SELECT Id, Email, ContactId, Contact.AccountId
FROM User
WHERE Id = :UserInfo.getUserId()
LIMIT 1
];
List<Donor__c> donors = [
SELECT Id, Name, Email__c, Phone__c, Account__c
FROM Donor__c
WHERE Email__c = :currentUser.Email
LIMIT 1
];
if (donors.isEmpty() && currentUser.Contact != null && currentUser.Contact.AccountId != null) {
donors = [
SELECT Id, Name, Email__c, Phone__c, Account__c
FROM Donor__c
WHERE Account__c = :currentUser.Contact.AccountId
LIMIT 1
];
}
if (donors.isEmpty()) {
throw new AuraHandledException('Donor profile not found.');
}
return donors[0];
}
@AuraEnabled(cacheable=true)
public static List<InstitutionItem> getVerifiedInstitutions() {
Map<Id, Decimal> activeNeedCounts = new Map<Id, Decimal>();
for (AggregateResult result : [
SELECT Institution__c institutionId, COUNT(Id) needCount
FROM Donation_Need__c
WHERE Institution__r.Verification_Status__c = 'Verified'
AND Remaining_Quantity__c > 0
AND Status__c IN ('Open', 'Partially Fulfilled')
AND (Needed_By__c = NULL OR Needed_By__c >= TODAY)
WITH USER_MODE
GROUP BY Institution__c
]) {
activeNeedCounts.put(
(Id) result.get('institutionId'),
(Decimal) result.get('needCount')
);
}
List<InstitutionItem> results = new List<InstitutionItem>();
for (Institution__c institution : [
SELECT Id, Name, Institution_Type__c, Address__c, City__c,
State__c, Description__c, Verification_Status__c,
Food_Donation_Availability__c,
Active_Hours_Start__c, Active_Hours_End__c
FROM Institution__c
WHERE Verification_Status__c = 'Verified'
WITH USER_MODE
ORDER BY Name ASC
LIMIT 200
]) {
InstitutionItem item = new InstitutionItem();
item.recordId = institution.Id;
item.name = institution.Name;
item.institutionType = institution.Institution_Type__c;
item.address = institution.Address__c;
item.city = institution.City__c;
item.state = institution.State__c;
item.description = institution.Description__c;
item.verificationStatus = institution.Verification_Status__c;
item.foodAvailability = institution.Food_Donation_Availability__c;
item.activeNeeds = activeNeedCounts.containsKey(institution.Id)
? activeNeedCounts.get(institution.Id)
: 0;
item.activeHoursStart = institution.Active_Hours_Start__c;
item.activeHoursEnd = institution.Active_Hours_End__c;
results.add(item);
}
return results;
}
@AuraEnabled(cacheable=true)
public static List<MyDonationItem> getMyDonations() {
Donor__c donor = getAuthenticatedDonor();
List<MyDonationItem> results = new List<MyDonationItem>();
String donorIdValue = String.escapeSingleQuotes(String.valueOf(donor.Id));
List<Donation__c> donations = Database.query(
'SELECT Id, Name, Donation_Type__c, Institution__r.Name, ' +
 'Donation_Date__c, Quantity_Donated__c, ' +
 'Donation_Amount__c, Donation_Status__c, ' +
 'Delivery_Status__c, Payment_Method__c, Description__c ' +
 'FROM Donation__c ' +
 'WHERE Donor__c = \'' + donorIdValue + '\' ' +
 'ORDER BY Donation_Date__c DESC NULLS LAST ' +
 'LIMIT 200'
);
for (Donation__c donation : donations) {
MyDonationItem item = new MyDonationItem();
item.recordId = donation.Id;
item.name = donation.Name;
item.donationType = donation.Donation_Type__c;
item.institutionName = donation.Institution__r != null
? donation.Institution__r.Name
: '';
item.donationDate = donation.Donation_Date__c;
item.quantity = donation.Quantity_Donated__c;
item.amount = donation.Donation_Amount__c;
item.donationStatus = donation.Donation_Status__c;
item.deliveryStatus = donation.Delivery_Status__c;
item.paymentMethod = donation.Payment_Method__c;
item.description = donation.Description__c;
item.canCancel = (donation.Donation_Status__c == 'Pledged'
|| donation.Donation_Status__c == 'Accepted')
&& donation.Delivery_Status__c != 'Delivered';
results.add(item);
}
return results;
}
@AuraEnabled(cacheable=true)
public static List<FoodDonationItem> getMyFoodDonations() {
Donor__c donor = getAuthenticatedDonor();
Id donorId = donor.Id;
List<FoodDonationItem> results = new List<FoodDonationItem>();
for (Food_Donation__c donation : [
SELECT Id, Name, Food_Category__c, Quantity_Available__c,
Unit__c, Receiving_Institution__r.Name,
Food_Donation_Status__c, Available_Until__c,
Pickup_Address__c, Food_Description__c,
Institution_Contact_Number__c
FROM Food_Donation__c
WHERE Donor__c = :donorId
ORDER BY CreatedDate DESC
LIMIT 200
]) {
FoodDonationItem item = new FoodDonationItem();
item.recordId = donation.Id;
item.name = donation.Name;
item.category = donation.Food_Category__c;
item.quantity = donation.Quantity_Available__c;
item.unit = donation.Unit__c;
item.institutionName = donation.Receiving_Institution__r != null
? donation.Receiving_Institution__r.Name
: '';
item.status = donation.Food_Donation_Status__c;
item.availableUntil = donation.Available_Until__c;
item.pickupAddress = donation.Pickup_Address__c;
item.description = donation.Food_Description__c;
item.institutionPhone = donation.Institution_Contact_Number__c;
item.canCancel = donation.Food_Donation_Status__c != 'Collected'
&& donation.Food_Donation_Status__c != 'Cancelled'
&& donation.Food_Donation_Status__c != 'Expired';
results.add(item);
}
return results;
}
@AuraEnabled(cacheable=true)
public static List<NotificationItem> getDonorNotifications() {
Donor__c donor = getAuthenticatedDonor();
Id donorId = donor.Id;
List<NotificationItem> results = new List<NotificationItem>();
for (Donation__c donation : [
SELECT Id, Name, Donation_Status__c, Delivery_Status__c,
LastModifiedDate, Donation_Type__c, Institution__r.Name
FROM Donation__c
WHERE Donor__c = :donorId
ORDER BY LastModifiedDate DESC
LIMIT 100
]) {
NotificationItem item = new NotificationItem();
item.recordId = donation.Id;
item.title = 'Donation update';
item.message = donation.Name + ': ' +
(String.isBlank(donation.Delivery_Status__c)
? donation.Donation_Status__c
: donation.Delivery_Status__c);
item.createdDate = donation.LastModifiedDate;
item.category = 'Donation';
item.isRead = false;
results.add(item);
}
for (Food_Donation__c donation : [
SELECT Id, Name, Food_Donation_Status__c, LastModifiedDate
FROM Food_Donation__c
WHERE Donor__c = :donorId
ORDER BY LastModifiedDate DESC
LIMIT 100
]) {
NotificationItem item = new NotificationItem();
item.recordId = donation.Id;
item.title = 'Food donation update';
item.message = donation.Name + ': ' + donation.Food_Donation_Status__c;
item.createdDate = donation.LastModifiedDate;
item.category = 'Food';
item.isRead = false;
results.add(item);
}
return results;
}
@AuraEnabled(cacheable=true)
public static DashboardData getDonorDashboard() {
Donor__c donor = getAuthenticatedDonor();
Id donorId = donor.Id;
DashboardData result = new DashboardData();
result.donorName = donor.Name;
result.totalDonations = 0;
result.activePledges = 0;
result.deliveredDonations = 0;
result.acknowledgedDonations = 0;
result.recentActivity = new List<DonationItem>();
result.availableNeeds = new List<NeedItem>();
List<Donation__c> donations = [
SELECT Id, Name, Donation_Status__c,
Donation_Type__c, Donation_Amount__c,
Donation_Date__c, Institution__r.Name
FROM Donation__c
WHERE Donor__c = :donorId
ORDER BY CreatedDate DESC
LIMIT 200
];
result.totalDonations = donations.size();
for (Donation__c donation : donations) {
String statusValue = donation.Donation_Status__c == null
? ''
: donation.Donation_Status__c.toLowerCase();
if (statusValue.contains('acknowledged')) {
result.acknowledgedDonations++;
} else if (statusValue == 'accepted') {
result.acknowledgedDonations++;
} else if (statusValue == 'received' || statusValue == 'delivered') {
result.deliveredDonations++;
} else if (
!statusValue.contains('cancelled') &&
!statusValue.contains('canceled')
) {
result.activePledges++;
}
if (result.recentActivity.size() < 5) {
DonationItem item = new DonationItem();
item.recordId = donation.Id;
item.name = donation.Name;
item.status = donation.Donation_Status__c;
item.donationType = donation.Donation_Type__c;
item.amount = donation.Donation_Amount__c;
item.donationDate = donation.Donation_Date__c;
item.institutionName =
donation.Institution__r != null
? donation.Institution__r.Name
: 'Institution';
result.recentActivity.add(item);
}
}
List<Donation_Need__c> needs = [
SELECT Id, Name, Category__c, Description__c,
Remaining_Quantity__c, Urgency__c, Unit__c, Status__c,
Needed_By__c, Institution__r.Name
FROM Donation_Need__c
WHERE Remaining_Quantity__c > 0
AND Status__c IN ('Open', 'Partially Fulfilled')
AND Institution__r.Verification_Status__c = 'Verified'
AND (Needed_By__c = NULL OR Needed_By__c >= TODAY)
WITH USER_MODE
ORDER BY Needed_By__c ASC NULLS LAST
LIMIT 5
];
for (Donation_Need__c need : needs) {
NeedItem item = new NeedItem();
item.recordId = need.Id;
item.name = need.Name;
item.category = need.Category__c;
item.description = need.Description__c;
item.remainingQuantity = need.Remaining_Quantity__c;
item.urgency = need.Urgency__c;
item.neededBy = need.Needed_By__c;
item.unit = need.Unit__c;
item.status = need.Status__c;
item.institutionName =
need.Institution__r != null
? need.Institution__r.Name
: 'Institution';
result.availableNeeds.add(item);
}
return result;
}
public class DonationRequest {
@AuraEnabled public Id needId { get; set; }
@AuraEnabled public Decimal quantity { get; set; }
@AuraEnabled public String donationType { get; set; }
@AuraEnabled public Decimal amount { get; set; }
@AuraEnabled public String paymentMethod { get; set; }
@AuraEnabled public String description { get; set; }
}
@AuraEnabled
public static Id submitDonation(DonationRequest request) {
if (request == null || request.needId == null) {
throw new AuraHandledException('Please select a donation need.');
}
String donationType = String.isBlank(request.donationType)
? 'Goods'
: request.donationType.trim();
if (donationType != 'Goods' && donationType != 'Money') {
throw new AuraHandledException('Please select a valid donation type.');
}
if (donationType == 'Goods' &&
(request.quantity == null || request.quantity <= 0)) {
throw new AuraHandledException('Enter a valid donation quantity.');
}
if (donationType == 'Money' &&
(request.amount == null || request.amount <= 0)) {
throw new AuraHandledException('Enter a valid donation amount.');
}
if (donationType == 'Money' && !String.isBlank(request.paymentMethod)) {
Set<String> allowedPaymentMethods = new Set<String>{
'Cash', 'UPI', 'Bank Transfer', 'Online Payment',
'Physical Handover'
};
if (!allowedPaymentMethods.contains(request.paymentMethod)) {
throw new AuraHandledException('Please select a valid payment method.');
}
}
Donor__c donor = getAuthenticatedDonor();
Donation_Need__c need = [
SELECT Id, Name, Institution__c, Status__c,
Remaining_Quantity__c, Needed_By__c,
Institution__r.Verification_Status__c,
Institution__r.Food_Donation_Availability__c
FROM Donation_Need__c
WHERE Id = :request.needId
LIMIT 1
FOR UPDATE
];
if (need.Institution__c == null) {
throw new AuraHandledException('No institution is linked to this need.');
}
if (need.Institution__r.Verification_Status__c != 'Verified') {
throw new AuraHandledException('This need belongs to an unverified institution.');
}
if (need.Status__c == 'Fulfilled' || need.Status__c == 'Closed') {
throw new AuraHandledException('This donation need is no longer available.');
}
if (need.Needed_By__c != null && need.Needed_By__c < Date.today()) {
throw new AuraHandledException('This donation need has expired.');
}
if (donationType == 'Goods') {
if (need.Remaining_Quantity__c == null || need.Remaining_Quantity__c <= 0) {
throw new AuraHandledException('This donation need is already fulfilled.');
}
if (request.quantity > need.Remaining_Quantity__c) {
throw new AuraHandledException(
'Requested quantity exceeds the remaining requirement.'
);
}
}
Donation__c donation = new Donation__c();
donation.Name = 'Donation - ' + need.Name;
donation.Donation_Need__c = need.Id;
donation.Donor__c = donor.Id;
donation.Donor_Name__c = donor.Name;
donation.Institution__c = need.Institution__c;
donation.Donation_Amount__c = request.amount;
donation.Donation_Date__c = Date.today();
donation.Donation_Type__c = donationType;
donation.Donation_Status__c = 'Pledged';
donation.Payment_Method__c = String.isBlank(request.paymentMethod)
? null
: request.paymentMethod;
donation.Description__c = request.description;
if (donationType == 'Goods') {
donation.Quantity_Donated__c = request.quantity;
}
insert donation;
return donation.Id;
}
@AuraEnabled
public static Id submitFoodDonation(FoodDonationRequest request) {
if (request == null || request.institutionId == null) {
throw new AuraHandledException('Please select a receiving institution.');
}
if (String.isBlank(request.name)) {
throw new AuraHandledException('Enter a food item name.');
}
if (String.isBlank(request.category)) {
throw new AuraHandledException('Please select a food category.');
}
if (request.quantity == null || request.quantity <= 0) {
throw new AuraHandledException('Enter a valid food quantity.');
}
if (String.isBlank(request.unit)) {
throw new AuraHandledException('Please select a unit.');
}
if (request.availableUntil == null || request.availableUntil <= Datetime.now()) {
throw new AuraHandledException('Enter a future expiry time.');
}
Donor__c donor = getAuthenticatedDonor();
Institution__c institution = [
SELECT Id, Name, Verification_Status__c,
Food_Donation_Availability__c,
Active_Hours_Start__c, Active_Hours_End__c
FROM Institution__c
WHERE Id = :request.institutionId
LIMIT 1
FOR UPDATE
];
if (institution.Verification_Status__c != 'Verified') {
throw new AuraHandledException('Please choose a verified institution.');
}
if (institution.Food_Donation_Availability__c != 'Active') {
throw new AuraHandledException('This institution is not accepting food donations.');
}
if (institution.Active_Hours_Start__c != null &&
institution.Active_Hours_End__c != null) {
String currentTime = Datetime.now().format('HH:mm:ss', 'Asia/Kolkata');
List<String> parts = currentTime.split(':');
Time nowTime = Time.newInstance(
Integer.valueOf(parts[0]),
Integer.valueOf(parts[1]),
Integer.valueOf(parts[2]),
0
);
            Boolean withinPickupHours;
            if (institution.Active_Hours_Start__c <
                institution.Active_Hours_End__c) {
                withinPickupHours = nowTime >= institution.Active_Hours_Start__c &&
                    nowTime < institution.Active_Hours_End__c;
            } else if (institution.Active_Hours_Start__c >
                       institution.Active_Hours_End__c) {
                withinPickupHours = nowTime >= institution.Active_Hours_Start__c ||
                    nowTime < institution.Active_Hours_End__c;
            } else {
                withinPickupHours = false;
            }

            if (!withinPickupHours) {
throw new AuraHandledException('The institution is outside its active pickup hours.');
}
}
Set<String> categories = new Set<String>{
'Vegetarian', 'Non-Vegetarian', 'Vegan', 'Mixed'
};
Set<String> units = new Set<String>{
'Meals', 'Kg', 'Packets', 'Boxes'
};
if (!categories.contains(request.category)) {
throw new AuraHandledException('Please select a valid food category.');
}
if (!units.contains(request.unit)) {
throw new AuraHandledException('Please select a valid unit.');
}
Food_Donation__c donation = new Food_Donation__c();
donation.Name = request.name.trim();
donation.Donor__c = donor.Id;
donation.Receiving_Institution__c = institution.Id;
donation.Food_Category__c = request.category;
donation.Quantity_Available__c = request.quantity;
donation.Unit__c = request.unit;
donation.Food_Donation_Status__c = 'Requested';
donation.Pickup_Address__c = String.isBlank(request.pickupAddress)
? 'Self Drop-off at Institution'
: request.pickupAddress.trim();
donation.Available_Until__c = request.availableUntil;
donation.Contact_Phone__c = String.isBlank(request.contactPhone)
? donor.Phone__c
: request.contactPhone.trim();
donation.Food_Description__c = request.description;
try {
insert donation;
} catch (DmlException error) {
throw new AuraHandledException(
'Unable to save food donation: ' + error.getDmlMessage(0)
);
}
return donation.Id;
}
@AuraEnabled
public static void cancelDonation(Id donationId) {
if (donationId == null) {
throw new AuraHandledException('Please select a donation.');
}
Donor__c donor = getAuthenticatedDonor();
Id donorId = donor.Id;
Donation__c donation = [
SELECT Id, Donation_Status__c, Delivery_Status__c
FROM Donation__c
WHERE Id = :donationId
AND Donor__c = :donorId
LIMIT 1
FOR UPDATE
];
if (donation.Donation_Status__c == 'Cancelled') {
throw new AuraHandledException('This donation is already cancelled.');
}
if (donation.Donation_Status__c != 'Pledged' &&
donation.Donation_Status__c != 'Accepted' ||
donation.Delivery_Status__c == 'Delivered') {
throw new AuraHandledException('This donation can no longer be cancelled.');
}
donation.Donation_Status__c = 'Cancelled';
update donation;
}
@AuraEnabled
public static void cancelFoodDonation(Id donationId) {
if (donationId == null) {
throw new AuraHandledException('Please select a food donation.');
}
Donor__c donor = getAuthenticatedDonor();
Id donorId = donor.Id;
Food_Donation__c donation = [
SELECT Id, Food_Donation_Status__c
FROM Food_Donation__c
WHERE Id = :donationId
AND Donor__c = :donorId
LIMIT 1
FOR UPDATE
];
if (donation.Food_Donation_Status__c == 'Collected' ||
donation.Food_Donation_Status__c == 'Cancelled' ||
donation.Food_Donation_Status__c == 'Expired') {
throw new AuraHandledException('This food donation can no longer be cancelled.');
}
donation.Food_Donation_Status__c = 'Cancelled';
update donation;
}
}
