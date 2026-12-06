
public with sharing class HopeBridgeRegistrationController {

    private static final String DEFAULT_OWNER_SETTING = 'Default';

    private static Id getConfiguredAccountOwner() {
        HopeBridgeRegistrationSettings__mdt settings =
            HopeBridgeRegistrationSettings__mdt.getInstance(DEFAULT_OWNER_SETTING);

        if (String.isBlank(settings.Owner_User_Id__c)) {
            throw new AuraHandledException(
                'Account owner configuration is missing. Please configure HopeBridge registration settings.'
            );
        }

        return resolveAccountOwner(settings.Owner_User_Id__c.trim());
    }

    @TestVisible
    private static Id resolveAccountOwner(String configuredOwnerId) {
        if (String.isBlank(configuredOwnerId)) {
            throw new AuraHandledException(
                'Account owner configuration is missing. Please configure HopeBridge registration settings.'
            );
        }

        try {
            Id ownerId = (Id) configuredOwnerId;

            if (!String.valueOf(ownerId).startsWith('005')) {
                throw new AuraHandledException(
                    'Configured HopeBridge Account owner must be a valid User ID.'
                );
            }

            List<User> owners = [
                SELECT Id, IsActive
                FROM User
                WHERE Id = :ownerId
                LIMIT 1
            ];

            if (owners.isEmpty() || !owners[0].IsActive) {
                throw new AuraHandledException(
                    'Configured HopeBridge Account owner must be an active User.'
                );
            }

            return owners[0].Id;
        } catch (Exception error) {
            if (error instanceof AuraHandledException) {
                throw error;
            }

            throw new AuraHandledException(
                'Configured HopeBridge Account owner is invalid.'
            );
        }
    }

    public class RegistrationRequest {
        @AuraEnabled public String role;
        @AuraEnabled public String fullName;
        @AuraEnabled public String email;
        @AuraEnabled public String mobile;
        @AuraEnabled public String password;
        @AuraEnabled public String address;
        @AuraEnabled public String city;
        @AuraEnabled public String state;

        // Donor fields
        @AuraEnabled public String donorType;
        @AuraEnabled public String preferredCategory;

        // Institution fields
        @AuraEnabled public String institutionName;
        @AuraEnabled public String institutionType;
        @AuraEnabled public String registrationNumber;
        @AuraEnabled public String description;
        @AuraEnabled public String fileName;
        @AuraEnabled public String base64FileData;
    }

    @AuraEnabled
    public static String registerUser(String payloadJson) {

        if (String.isBlank(payloadJson)) {
            throw new AuraHandledException('Registration details are missing.');
        }

        RegistrationRequest req;

        try {
            req = (RegistrationRequest) JSON.deserialize(
                payloadJson, RegistrationRequest.class
            );
        } catch (Exception e) {
            throw new AuraHandledException('Invalid registration details.');
        }

        if (!Schema.sObjectType.Account.isCreateable() ||
            !Schema.sObjectType.Contact.isCreateable() ||
            !Schema.sObjectType.Donor__c.isCreateable() ||
            !Schema.sObjectType.Institution__c.isCreateable()) {
            throw new AuraHandledException(
                'Registration is unavailable because required account records cannot be created.'
            );
        }

        if (req == null ||
            (req.role != 'Donor' && req.role != 'Institution')) {
            throw new AuraHandledException('Please select a valid account type.');
        }

        if (String.isBlank(req.fullName) ||
            String.isBlank(req.email) ||
            String.isBlank(req.mobile) ||
            String.isBlank(req.password) ||
            String.isBlank(req.city) ||
            String.isBlank(req.state)) {
            throw new AuraHandledException('Please complete all required fields.');
        }

        req.email = req.email.trim().toLowerCase();
        req.fullName = req.fullName.trim();

        if (!Pattern.matches('^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$', req.email)) {
            throw new AuraHandledException('Enter a valid email address.');
        }

        if (!Pattern.matches('^[0-9]{10}$', req.mobile)) {
            throw new AuraHandledException('Enter a valid 10-digit mobile number.');
        }

        if (req.password.length() < 8 ||
            !Pattern.compile('(?=.*[A-Za-z])(?=.*[0-9])')
                .matcher(req.password).find()) {
            throw new AuraHandledException(
                'Password must contain at least 8 characters, including letters and numbers.'
            );
        }

        if (req.role == 'Institution') {
            if (String.isBlank(req.institutionName) ||
                String.isBlank(req.institutionType) ||
                String.isBlank(req.registrationNumber) ||
                String.isBlank(req.address) ||
                String.isBlank(req.description)) {
                throw new AuraHandledException(
                    'Please complete all required institution details.'
                );
            }
        } else if (String.isBlank(req.donorType)) {
            throw new AuraHandledException('Please select a donor type.');
        }

        HopeBridgeRegistrationSettings__mdt settings =
            HopeBridgeRegistrationSettings__mdt.getInstance(DEFAULT_OWNER_SETTING);

        if (settings == null) {
            throw new AuraHandledException(
                'Registration settings are missing. Please configure HopeBridge registration settings.'
            );
        }

        String profileId = req.role == 'Donor'
            ? settings.Donor_Profile_Id__c
            : settings.Institution_Profile_Id__c;

        if (String.isBlank(profileId)) {
            throw new AuraHandledException(
                'The configured external user profile could not be found.'
            );
        }
        List<User> existingUsers = [
            SELECT Id
            FROM User
            WHERE Username = :req.email OR Email = :req.email
            LIMIT 1
        ];
        if (!existingUsers.isEmpty()) {
            throw new AuraHandledException(
                'An account with this email address already exists.'
            );
        }

        Savepoint sp = Database.setSavepoint();
        String registrationStage = 'Account creation';

        try {
            Id registrationAccountId;

            if (UserInfo.getUserType() == 'Guest') {
                if (String.isBlank(settings.Pool_Account_Id__c)) {
                    throw new AuraHandledException(
                        'Registration pool Account is not configured.'
                    );
                }

                try {
                    registrationAccountId = (Id) settings.Pool_Account_Id__c;
                    if (registrationAccountId.getSObjectType() != Account.SObjectType) {
                        throw new AuraHandledException(
                            'Configured registration pool Account is invalid.'
                        );
                    }
                } catch (Exception error) {
                    throw new AuraHandledException(
                        'Configured registration pool Account is invalid.'
                    );
                }
            } else {
                String accountName = req.role == 'Institution'
                    ? req.institutionName.trim()
                    : req.fullName + ' Household';

                Account acc = new Account(
                    Name = accountName,
                    OwnerId = getConfiguredAccountOwner(),
                    BillingStreet = req.address,
                    BillingCity = req.city,
                    BillingState = req.state,
                    BillingCountry = 'India'
                );
                insert acc;
                registrationAccountId = acc.Id;
            }

            registrationStage = 'Contact creation';

            List<String> nameParts = req.fullName.split('\\s+');
            String lastName = nameParts[nameParts.size() - 1];
            String firstName = '';

            if (nameParts.size() > 1) {
                List<String> firstParts = new List<String>();
                for (Integer i = 0; i < nameParts.size() - 1; i++) {
                    firstParts.add(nameParts[i]);
                }
                firstName = String.join(firstParts, ' ');
            }

            Contact con = new Contact(
                FirstName = firstName,
                LastName = lastName,
                Email = req.email,
                Phone = req.mobile,
                MailingStreet = req.address,
                MailingCity = req.city,
                MailingState = req.state,
                MailingCountry = 'India',
                AccountId = registrationAccountId
            );
            insert con;
            registrationStage = req.role == 'Donor'
                ? 'Donor profile creation'
                : 'Institution profile creation';

            if (req.role == 'Donor') {

                Donor__c donor = new Donor__c(
                    Name = req.fullName,
                    Email__c = req.email,
                    Phone__c = req.mobile,
                    Address__c = req.address,
                    City__c = req.city,
                    State__c = req.state,
                    Donor_Type__c = req.donorType,
                    Preferred_Donation_Category__c =
                        req.preferredCategory,
                    Account__c = registrationAccountId
                );
                insert donor;

            } else {

                Institution__c institution = new Institution__c(
                    Name = req.institutionName.trim(),
                    Institution_Type__c = req.institutionType,
                    Registration_Number__c = req.registrationNumber,
                    Email__c = req.email,
                    Phone__c = req.mobile,
                    Address__c = req.address,
                    City__c = req.city,
                    State__c = req.state,
                    Description__c = req.description,
                    Verification_Status__c = 'Pending',
                    Account__c = registrationAccountId
                );
                insert institution;

                if (req.role == 'Institution' &&
                    String.isNotBlank(req.base64FileData) &&
                    String.isNotBlank(req.fileName)) {

                    ContentVersion cv = new ContentVersion(
                        Title = req.fileName,
                        PathOnClient = req.fileName,
                        VersionData = EncodingUtil.base64Decode(
                            req.base64FileData
                        ),
                        FirstPublishLocationId = institution.Id
                    );
                    insert cv;
                }
            }

            registrationStage = 'Certificate upload';

            String cleanName = String.isBlank(lastName)
                ? 'hopebridge'
                : lastName.replaceAll('[^a-zA-Z0-9]', '');

            if (String.isBlank(cleanName)) {
                cleanName = 'hopebridge';
            }

            String aliasPrefix = cleanName.substring(
                0,
                Math.min(5, cleanName.length())
            );

            String randomHex = EncodingUtil.convertToHex(
                Crypto.generateAesKey(128)
            );

            String suffix = randomHex.substring(
                0,
                Math.min(3, randomHex.length())
            );

            User portalUser = new User(
                FirstName = firstName,
                LastName = lastName,
                Email = req.email,
                Username = req.email,
                Alias = (aliasPrefix + suffix).substring(
                    0,
                    Math.min(8, (aliasPrefix + suffix).length())
                ),
                CommunityNickname = 'hb' + suffix +
                    String.valueOf(DateTime.now().getTime()),
                ProfileId = profileId,
                ContactId = con.Id,
                TimeZoneSidKey = 'Asia/Kolkata',
                LocaleSidKey = 'en_IN',
                EmailEncodingKey = 'UTF-8',
                LanguageLocaleKey = 'en_US'
            );

            registrationStage = 'External User creation';

            String userId = Site.createExternalUser(
                portalUser, registrationAccountId, req.password
            );

            if (String.isBlank(userId)) {
                throw new AuraHandledException('Portal user creation failed. Please check the password and external-user configuration.');
            }

            if (req.role == 'Institution') {
                return 'PENDING_APPROVAL';
            }

            PageReference loginPage = Site.login(
                req.email, req.password, '/'
            );

            return loginPage != null
                ? loginPage.getUrl()
                : '/login';

        } catch (Exception e) {
            Database.rollback(sp);

            if (e instanceof AuraHandledException) {
                throw (AuraHandledException) e;
            }

            throw new AuraHandledException(
                'Registration could not be completed during ' + registrationStage
                + ': ' + e.getMessage()
            );
        }
    }
}
