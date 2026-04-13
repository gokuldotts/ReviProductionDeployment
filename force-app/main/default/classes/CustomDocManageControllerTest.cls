@isTest
public class CustomDocManageControllerTest {
    
    @testSetup
    static void setupTestData() {
        // Create Account and Opportunity
        Account acc = new Account(Name = 'Test Account');
        insert acc;
        
        Opportunity opp = new Opportunity(
            Name = 'Test Opp',
            StageName = 'Prospecting',
            CloseDate = Date.today(),
            AccountId = acc.Id
        );
        insert opp;
        
        // Create Document__c record linked to Opportunity
        Document__c doc = new Document__c(
            Opportunity__c = opp.Id,
            Document_Name__c = 'Doc Name'
        );
        insert doc;
    }
    
    @isTest
    static void testGetDocMetaDataInfo() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Test.startTest();
        List<Document_Set_Up_Config__mdt> result = CustomDocManageController.getDocMetaDataInfo(opp.Id);
        Test.stopTest();
        
        // No metadata may exist, but method should not throw
        System.assertNotEquals(null, result, 'Method should return a list (may be empty)');
    }
    
    @isTest
    static void testGetDocumentList() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Test.startTest();
        List<Document__c> docs = CustomDocManageController.getDocumentList(opp.Id, 'Opportunity');
        Test.stopTest();
        
        System.assertNotEquals(null, docs, 'Method should return list (may be empty)');
    }
    
    @isTest
    static void testAddFilesonRecord() {
        Document__c doc = [SELECT Id FROM Document__c LIMIT 1];
        
        // Fake file content
        String base64File = EncodingUtil.base64Encode(Blob.valueOf('Test File Content'));
        String fileName = 'TestFile.pdf';
        
        Test.startTest();
        Document__c updatedDoc = CustomDocManageController.addFilesonRecord(base64File, fileName, doc);
        Test.stopTest();
        
        System.assertNotEquals(null, updatedDoc.Content_Version_Id__c, 'ContentVersion should be linked');
        System.assertNotEquals(null, updatedDoc.Content_Document_Id__c, 'ContentDocument should be linked');
    }
    
    @isTest
    static void testCreateContentVersionAndLink() {
        // Test createContentVersion
        String base64File = EncodingUtil.base64Encode(Blob.valueOf('Another File'));
        ContentVersion cv = CustomDocManageController.createContentVersion(base64File, 'AnotherFile.pdf');
        System.assertNotEquals(null, cv.Id, 'ContentVersion should be inserted');
        
        // Test createContentLink
        Document__c doc = [SELECT Id FROM Document__c LIMIT 1];
        ContentDocumentLink cdl = CustomDocManageController.createContentLink(cv.Id, doc.Id);
        System.assertNotEquals(null, cdl.Id, 'ContentDocumentLink should be inserted');
    }
    
    @isTest
    static void testDeleteFile() {
        Document__c doc = [SELECT Id FROM Document__c LIMIT 1];
        
        // Add a ContentVersion + ContentDocumentLink first
        String base64File = EncodingUtil.base64Encode(Blob.valueOf('Delete Test File'));
        ContentVersion cv = CustomDocManageController.createContentVersion(base64File, 'DeleteFile.pdf');
        ContentDocumentLink cdl = CustomDocManageController.createContentLink(cv.Id, doc.Id);
        
        // Update document with content references
        doc.Content_Version_Id__c = cv.Id;
        doc.Content_Document_Id__c = cdl.ContentDocumentId;
        update doc;
        
        Test.startTest();
        CustomDocManageController.deleteFile(doc.Id);
        Test.stopTest();
        
    }
}