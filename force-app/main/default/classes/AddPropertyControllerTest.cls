@isTest
public class AddPropertyControllerTest {
    
    @testSetup
    static void setupData() {
        CRM_Admin_Assignment__c setting = new CRM_Admin_Assignment__c();
        setting.Name = 'Last Assigned UserId';
        setting.Last_Assigned_User__c = UserInfo.getUserId();
        insert setting;

        // Create an Account 
         RecordType accRt = [
            SELECT Id FROM RecordType WHERE SObjectType = 'Account' LIMIT 1
        ];

        Account acc = new Account(
            Name = 'Test Account',
            RecordTypeId = accRt.Id
        );
        insert acc;
        
        // Create a Unit__c record
        Product2 unit = new Product2(Name = 'Test Unit');
        insert unit;
        
        // Create Payment Plan linked to Unit
        Payment_Plan__c plan = new Payment_Plan__c(
            Name = 'Test Plan',
            Unit__c = unit.Id
        );
        insert plan;
        
        // Create Opportunity without Unit
        Opportunity opp1 = new Opportunity(
            Name = 'Opp Without Unit',
            StageName = 'Prospecting',
            CloseDate = Date.today(),
            AccountId = acc.Id,
            Primary_Email__c = 'test@example.com'
        );
        insert opp1;
        
        // Create Opportunity with Unit
        Opportunity opp2 = new Opportunity(
            Name = 'Opp With Unit',
            StageName = 'Prospecting',
            CloseDate = Date.today(),
            AccountId = acc.Id,
            Primary_Email__c = 'test2@example.com',
            Unit__c = unit.Id
        );
        insert opp2;
    }
            
    @isTest
    static void testAssignUnitToOpportunity_Success() {
        Opportunity opp = [SELECT Id, Unit__c FROM Opportunity WHERE Unit__c = null LIMIT 1];
        Product2 unit = [SELECT Id FROM Product2 LIMIT 1];
        
        Test.startTest();
        String result = AddPropertyController.assignUnitToOpportunity(opp.Id, unit.Id);
        Test.stopTest();
        
        System.assertEquals('SUCCESS', result, 'Method should return SUCCESS');
        
        Opportunity updatedOpp = [SELECT Id, Unit__c FROM Opportunity WHERE Id = :opp.Id];
        System.assertEquals(unit.Id, updatedOpp.Unit__c, 'Unit__c should be updated');
    }
    
    @isTest
    static void testAssignUnitToOpportunity_Exception() {
        Opportunity opp = [SELECT Id, Unit__c FROM Opportunity WHERE Unit__c != null LIMIT 1];
        Product2 unit = [SELECT Id FROM Product2 LIMIT 1];
        
        Boolean exceptionThrown = false;
        try {
            Test.startTest();
            AddPropertyController.assignUnitToOpportunity(opp.Id, unit.Id);
            Test.stopTest();
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        System.assert(exceptionThrown, 'Exception should be thrown if Opportunity already has Unit__c');
    }
    
    @isTest
    static void testSendEmailToCustomer() {
        Product2 unit = [SELECT Id FROM Product2 LIMIT 1];
        Opportunity opp = [SELECT Id, Primary_Email__c FROM Opportunity WHERE Unit__c = null LIMIT 1];
        Payment_Plan__c plan = [SELECT Id FROM Payment_Plan__c LIMIT 1];
        
        Test.startTest();
        AddPropertyController.sendEmailToCustomer(plan.Id, opp.Id,unit.Id);
        Test.stopTest();
        
        // Validate ContentVersion was created
        List<ContentVersion> cv = [SELECT Id, ContentDocumentId FROM ContentVersion];
        System.assert(!cv.isEmpty(), 'ContentVersion should be created');
                
        // Validate EmailMessage
        List<EmailMessage> emails = [SELECT Id FROM EmailMessage];
        System.assert(!emails.isEmpty(), 'An EmailMessage should be logged');
    }
}