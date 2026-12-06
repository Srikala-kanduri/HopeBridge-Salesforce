@IsTest
private class InstitutionAvailabilityServiceTest {

    @IsTest
    static void testInstitutionWithinActiveHours() {
        Institution__c institution = new Institution__c(
            Name = 'Test Institution',
            Institution_Type__c = 'Orphanage',
            Registration_Number__c = 'TEST-001',
            Email__c = 'test1@example.com',
            Phone__c = '9876543210',
            Active_Hours_Start__c = Time.newInstance(8, 0, 0, 0),
            Active_Hours_End__c = Time.newInstance(20, 0, 0, 0),
            Food_Donation_Availability__c = 'Inactive'
        );
        insert institution;

        InstitutionAvailabilityService.updateAvailability(
            Time.newInstance(12, 0, 0, 0)
        );

        Institution__c result = [
            SELECT Food_Donation_Availability__c
            FROM Institution__c
            WHERE Id = :institution.Id
        ];

        System.assertEquals('Active', result.Food_Donation_Availability__c);
    }

    @IsTest
    static void testInstitutionWithoutActiveHours() {
        Institution__c institution = new Institution__c(
            Name = 'Test Institution Without Hours',
            Institution_Type__c = 'Orphanage',
            Registration_Number__c = 'TEST-002',
            Email__c = 'test2@example.com',
            Phone__c = '9876543211',
            Food_Donation_Availability__c = 'Active'
        );
        insert institution;

        InstitutionAvailabilityService.updateAvailability(
            Time.newInstance(12, 0, 0, 0)
        );

        Institution__c result = [
            SELECT Food_Donation_Availability__c
            FROM Institution__c
            WHERE Id = :institution.Id
        ];

        System.assertEquals('Inactive', result.Food_Donation_Availability__c);
    }

    @IsTest
    static void testInstitutionOvernightHours() {
        Institution__c institution = new Institution__c(
            Name = 'Overnight Test Institution',
            Institution_Type__c = 'Orphanage',
            Registration_Number__c = 'TEST-003',
            Email__c = 'test3@example.com',
            Phone__c = '9876543212',
            Active_Hours_Start__c = Time.newInstance(20, 0, 0, 0),
            Active_Hours_End__c = Time.newInstance(6, 0, 0, 0),
            Food_Donation_Availability__c = 'Inactive'
        );
        insert institution;

        InstitutionAvailabilityService.updateAvailability(
            Time.newInstance(23, 0, 0, 0)
        );

        Institution__c result = [
            SELECT Food_Donation_Availability__c
            FROM Institution__c
            WHERE Id = :institution.Id
        ];

        System.assertEquals('Active', result.Food_Donation_Availability__c);
    }
}
