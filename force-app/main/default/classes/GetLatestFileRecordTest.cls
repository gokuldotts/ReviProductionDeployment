@IsTest
public class GetLatestFileRecordTest {
    
    @IsTest
    static void testGetLatestFile() {
        
        //Create Opportunity (recordId)
        Opportunity opp = new Opportunity(
            Name = 'Test Opportunity',
            StageName = 'Prospecting',
            CloseDate = Date.today()
        );
        insert opp;
        
        //Create Document__c record
        Document__c doc = new Document__c(
            Document_Name__c = 'Reservation Form',
            Opportunity__c = opp.Id
        );
        insert doc;
        
        //Create ContentVersion (File)
        ContentVersion cv = new ContentVersion(
            Title = 'Test File',
            PathOnClient = 'TestFile.pdf',
            VersionData = Blob.valueOf('Test Content')
        );
        insert cv;
        
        //Get ContentDocumentId
        cv = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
        
        //Link file to Opportunity
        ContentDocumentLink cdlOpp = new ContentDocumentLink(
            ContentDocumentId = cv.ContentDocumentId,
            LinkedEntityId = opp.Id,
            ShareType = 'V'
        );
        insert cdlOpp;
        
        Test.startTest();
        ContentVersion result = GetLatestFileRecord.getLatestFile(opp.Id,'Reservation Form');
        Test.stopTest();
        
        //Validate result
        System.assertNotEquals(null, result, 'Latest file should be returned');
    }
    
    @IsTest
    static void testGetLatestFile_NoLinks() {
        
        Opportunity opp = new Opportunity(
            Name = 'No File Opportunity',
            StageName = 'Prospecting',
            CloseDate = Date.today()
        );
        insert opp;
        
        Test.startTest();
        ContentVersion result = GetLatestFileRecord.getLatestFile(
            opp.Id,
            'Reservation Form'
        );
        Test.stopTest();
        
        System.assertEquals(null, result, 'Should return null when no files exist');
    }
    
    @IsTest
    static void testContractGetLatestFile() {
        
        Profile stdProfile = [
            SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1
        ];
        
        User admin1 = new User(
            Alias = 'adm1',
            Email = 'adm1@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Admin1',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = stdProfile.Id,
            TimeZoneSidKey = 'Asia/Kolkata',
            Username = 'adm1' + System.currentTimeMillis() + '@test.com'
        );
        insert admin1;
        
        insert new Contract_Assignment__c(
            Name = 'Last Assigned UserId',
            Last_Assigned_User__c = admin1.Id
        );
        
        
        Id businessRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Business_Account').getRecordTypeId();
        Account acc = new Account(
            RecordTypeId = businessRtId,
            Name = 'Test Account'
        );
        insert acc;
        
        Contract con = new Contract(
            Name = 'Test Contract',
            AccountId = acc.Id,
            StartDate  = Date.today(), 
            Status = 'Draft',
            ContractTerm = 2 
        );
        insert con;
        
        ContentVersion cv = new ContentVersion(
            Title = 'Test Contract File',
            PathOnClient = 'TestContract.pdf',
            VersionData = Blob.valueOf('Test file content'),
            IsMajorVersion = true
        );
        insert cv;
        
        ContentVersion cvInserted = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
        ];
        
        ContentDocumentLink cdl = new ContentDocumentLink(
            ContentDocumentId = cvInserted.ContentDocumentId,
            LinkedEntityId = con.Id,
            ShareType = 'V',       // Viewer
            Visibility = 'AllUsers'
        );
        insert cdl;
        
        
        Test.startTest();
        ContentVersion result = GetLatestFileRecord.getLatestFile(
            con.Id,
            'SPA Document'
        );
        Test.stopTest();
    }
}