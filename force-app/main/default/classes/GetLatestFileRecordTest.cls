@IsTest
public class GetLatestFileRecordTest {
    
    @IsTest
    static void testGetLatestFile_Opportunity() {
        
        // Create Opportunity
        Opportunity opp = new Opportunity(
            Name = 'Test Opportunity',
            StageName = 'Prospecting',
            CloseDate = Date.today(),
            Is_Reservation_In_Approval__c = false
        );
        insert opp;
        
        // Create Document__c
        Document__c doc = new Document__c(
            Document_Name__c = 'Reservation Form',
            Opportunity__c = opp.Id
        );
        insert doc;
        
        // Create File
        ContentVersion cv = new ContentVersion(
            Title = 'Test File',
            PathOnClient = 'TestFile.pdf',
            VersionData = Blob.valueOf('Test Content')
        );
        insert cv;
        
        cv = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
        
        // Link File to Opportunity
        insert new ContentDocumentLink(
            ContentDocumentId = cv.ContentDocumentId,
            LinkedEntityId = opp.Id,
            ShareType = 'V'
        );
        
        Test.startTest();
        GetLatestFileRecord.FileResponseWrapper result =
            GetLatestFileRecord.getLatestFile(opp.Id, 'Reservation Form');
        Test.stopTest();
        
        // Assertions
        System.assertNotEquals(null, result, 'Wrapper should not be null');
        System.assertNotEquals(null, result.file, 'File should be returned');
        System.assertEquals(false, result.isReservationInApproval, 'Approval flag should be false');
    }
    
    
    @IsTest
    static void testGetLatestFile_NoLinks() {
        
        Opportunity opp = new Opportunity(
            Name = 'No File Opportunity',
            StageName = 'Prospecting',
            CloseDate = Date.today(),
            Is_Reservation_In_Approval__c = true
        );
        insert opp;
        
        Test.startTest();
        GetLatestFileRecord.FileResponseWrapper result =
            GetLatestFileRecord.getLatestFile(opp.Id, 'Reservation Form');
        Test.stopTest();
        
        System.assertEquals(null, result.file, 'File should be null');
        System.assertEquals(true, result.isReservationInApproval, 'Approval flag should be true');
    }
    
    
    @IsTest
    static void testGetLatestFile_Contract() {
        
        // Create User
        Profile stdProfile = [
            SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1
        ];
        
        User usr = new User(
            Alias = 'test1',
            Email = 'test1@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'User',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = stdProfile.Id,
            TimeZoneSidKey = 'Asia/Kolkata',
            Username = 'test1' + System.currentTimeMillis() + '@test.com'
        );
        insert usr;
        
        insert new Contract_Assignment__c(
            Name = 'Last Assigned UserId',
            Last_Assigned_User__c = usr.Id
        );
        
        // Account
        Id businessRtId = Schema.SObjectType.Account
            .getRecordTypeInfosByDeveloperName()
            .get('Business_Account')
            .getRecordTypeId();
        
        Account acc = new Account(
            RecordTypeId = businessRtId,
            Name = 'Test Account'
        );
        insert acc;
        
        // Contract
        Contract con = new Contract(
            Name = 'Test Contract',
            AccountId = acc.Id,
            StartDate = Date.today(),
            Status = 'Draft',
            ContractTerm = 2
        );
        insert con;
        
        // File
        ContentVersion cv = new ContentVersion(
            Title = 'Test Contract File',
            PathOnClient = 'TestContract.pdf',
            VersionData = Blob.valueOf('Test content'),
            IsMajorVersion = true
        );
        insert cv;
        
        cv = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
        
        insert new ContentDocumentLink(
            ContentDocumentId = cv.ContentDocumentId,
            LinkedEntityId = con.Id,
            ShareType = 'V',
            Visibility = 'AllUsers'
        );
        
        Test.startTest();
        GetLatestFileRecord.FileResponseWrapper result =
            GetLatestFileRecord.getLatestFile(con.Id, 'SPA Document');
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Wrapper should not be null');
        System.assertNotEquals(null, result.file, 'File should be returned');
    }
}