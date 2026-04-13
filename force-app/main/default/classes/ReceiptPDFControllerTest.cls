@isTest
public class ReceiptPDFControllerTest {
    
    @isTest
    static void testReceiptPDFController() {
        // Create Account
        Profile p = [SELECT Id FROM Profile WHERE Name='Standard User' LIMIT 1];
        
        User crmUser = new User(
            FirstName = 'CRM',
            LastName = 'Admin',
            Email = 'crmadmin@test.com',
            Username = 'crmadmin' + System.currentTimeMillis() + '@test.com',
            Alias = 'crm',
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = p.Id
        );
        insert crmUser;
        
        // Required by assignCRM() trigger method
        insert new CRM_Admin_Assignment__c(
            Name = 'Last Assigned UserId',
            Last_Assigned_User__c = crmUser.Id
        );
        
        Account acc = new Account(Name = 'Test Buyer',Primary_Mobile_Number__c = '9876543210', Primary_Mobile_Code__c = '+91');
        insert acc;
        
        // Create Product2 (Unit)
        Product2 unit = new Product2(Name = 'Unit-101', Unit_Type__c = '1B');
        insert unit;
        
        // Create Opportunity
        Opportunity opp = new Opportunity(Name = 'Test Opportunity',StageName = 'Prospecting',
                                          CloseDate = Date.today().addDays(10),AccountId = acc.Id,Unit__c = unit.Id,Primary_Email__c = 'buyer@test.com');
        insert opp;
        
        // Create Receipt
        Receipt__c rec = new Receipt__c(Opportunity__c = opp.Id, Amount__c = 2000,Payment_Date__c = Date.today(),Payment_Type__c = 'Cash');
        insert rec;
        
        // Set page parameter
        Test.startTest();
        PageReference pageRef = Page.Receipt; // Create VF page "DummyPage" in your org
        Test.setCurrentPage(pageRef);
        ApexPages.currentPage().getParameters().put('id', rec.Id);
        
        // Call constructor
        ReceiptPDFController controller = new ReceiptPDFController();
        Test.stopTest();
        
        // Assertions
        System.assertEquals(acc.Name, controller.buyerName, 'Buyer Name should match');
        System.assertEquals('buyer@test.com', controller.buyerEmail, 'Buyer email mismatch');
        System.assertEquals('+919876543210', controller.buyerPhone, 'Buyer phone mismatch');
        System.assertEquals(unit.Name, controller.unitNo, 'Unit no mismatch');
        System.assertEquals(unit.Unit_Type__c, controller.unitType, 'Unit type mismatch');
    }
}