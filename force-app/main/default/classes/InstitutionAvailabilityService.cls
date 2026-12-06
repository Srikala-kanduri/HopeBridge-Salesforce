public class InstitutionAvailabilityService implements Schedulable {

    public void execute(SchedulableContext context) {
        String currentTime = Datetime.now().format(
            'HH:mm:ss', 'Asia/Kolkata'
        );

        List<String> parts = currentTime.split(':');
        Time nowTime = Time.newInstance(
            Integer.valueOf(parts[0]),
            Integer.valueOf(parts[1]),
            Integer.valueOf(parts[2]),
            0
        );

        updateAvailability(nowTime);
    }

    public static void updateAvailability(Time nowTime) {
        List<Institution__c> institutions = [
            SELECT Id,
                   Active_Hours_Start__c,
                   Active_Hours_End__c,
                   Food_Donation_Availability__c
            FROM Institution__c
        ];

        List<Institution__c> updates = new List<Institution__c>();

        for (Institution__c institution : institutions) {
            Boolean isActive = false;

            if (institution.Active_Hours_Start__c != null &&
                institution.Active_Hours_End__c != null) {

                if (institution.Active_Hours_Start__c < institution.Active_Hours_End__c) {
                    isActive = nowTime >= institution.Active_Hours_Start__c &&
                        nowTime < institution.Active_Hours_End__c;
                } else if (institution.Active_Hours_Start__c > institution.Active_Hours_End__c) {
                    isActive = nowTime >= institution.Active_Hours_Start__c ||
                        nowTime < institution.Active_Hours_End__c;
                }
            }

            String expectedStatus = isActive ? 'Active' : 'Inactive';

            if (institution.Food_Donation_Availability__c != expectedStatus) {
                institution.Food_Donation_Availability__c = expectedStatus;
                updates.add(institution);
            }
        }

        if (!updates.isEmpty()) {
            update updates;
        }
    }
}
