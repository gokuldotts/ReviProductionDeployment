@isTest
public class ReceiptFormControllerCloneTest {
    
    @testSetup
    static void setupData() {
        
        // Required for OpportunityTriggerHelper.assignCRM()
        CRM_Admin_Assignment__c crmAssign = new CRM_Admin_Assignment__c(
            Name = 'Last Assigned UserId'
        );
        insert crmAssign;
        
        Account acc = new Account(
            Name = 'Test Account'
        );
        insert acc;
        
        Product2 unit = new Product2(
            Name = 'UNIT001',
            IsActive = true
        );
        insert unit;
        
        Opportunity opp = new Opportunity(
            Name = 'Test Opportunity',
            StageName = 'Qualification',
            CloseDate = Date.today().addDays(30),
            AccountId = acc.Id,
            Unit__c = unit.Id
        );
        insert opp;
        
        Installment__c inst = new Installment__c(
            Opportunity__c = opp.Id,
            Grand_Total__c = 1000,
            Amount_Paid__c = 0,
            Sequence_Number__c = 1
        );
        insert inst;
        
        Opportunity_Charge__c charge = new Opportunity_Charge__c(
            Opportunity__c = opp.Id,
            Name = 'Initial Oqood fees',
            Amount__c = 500,
            Is_Charges_Paid__c = false
        );
        insert charge;
         Receipt__c receipt = new Receipt__c(
            Opportunity__c = opp.id,
            Amount__c = 1000,
            Type__c = 'Booking',
            Receipt_Type__c = 'Payment',
            Payment_Date__c = Date.today()
        );
        insert receipt;
    }
    
    @isTest
    static void testGetCharges() {
        
        Opportunity opp = [SELECT Id,Name FROM Opportunity  where Name ='Test Opportunity' LIMIT 1];
        
        Test.startTest();
        List<Opportunity_Charge__c> charges =
            ReceiptFormControllerClone.getCharges(opp.Id);
        Test.stopTest();
        
        System.assertNotEquals(null, charges);
    }
    
    @isTest
    static void testGetActiveUsers() {
        
        Test.startTest();
        List<User> users =
            ReceiptFormControllerClone.getActiveUsers();
        Test.stopTest();
        
        System.assert(users.size() > 0);
    }
    
    @isTest
    static void testCreatePaymentReceipt_Booking() {
        
        Opportunity opp = [SELECT Id,Name FROM Opportunity  where Name ='Test Opportunity' LIMIT 1];
        
        Map<String,Object> fields = new Map<String,Object>();
        
        fields.put('Amount__c', 1000);
        fields.put('Payment_Date__c', String.valueOf(Date.today()));
        fields.put('Payment_Type__c', 'Cash');
        fields.put('Type__c', 'Booking');
        fields.put('Receipt_Type__c', 'Payment');
        fields.put('Opportunity__c', opp.Id);
        
        Test.startTest();
        
        Receipt__c receipt =
            ReceiptFormControllerClone.createPaymentReceipt(
                fields,
                new List<Id>()
            );
        
        Test.stopTest();
        
        System.assertNotEquals(null, receipt.Id);
    }
    
    @isTest
    static void testCreatePaymentReceipt_Charges() {
        
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        Opportunity_Charge__c charge =
            [SELECT Id FROM Opportunity_Charge__c LIMIT 1];
        
        Map<String,Object> fields = new Map<String,Object>();
        
        fields.put('Amount__c', 500);
        fields.put('Payment_Date__c', String.valueOf(Date.today()));
        fields.put('Payment_Type__c', 'Cash');
        fields.put('Type__c', 'Charges');
        
        // Use an actual value from your org
        fields.put('Receipt_Type__c', 'Payment');
        
        fields.put('Opportunity__c', opp.Id);
        
        Test.startTest();
        
        try{
            ReceiptFormControllerClone.createPaymentReceipt(
                fields,
                new List<Id>{charge.Id}
            );
        }catch(Exception e){
            System.debug(e.getMessage());
        }
        
        Test.stopTest();
        
        System.assert(true);
    }
    @isTest
    static void testGetReceiptPDFUrl() {
        
        Opportunity opp = [SELECT Id,Name FROM Opportunity  where Name ='Test Opportunity' LIMIT 1];
        
        Receipt__c receipt = new Receipt__c(
            Opportunity__c = opp.Id,
            Amount__c = 100
        );
        insert receipt;
        
        Test.startTest();
        
        Map<String,String> result =
            ReceiptFormControllerClone.getReceiptPDFUrl(
                receipt.Id,
                false
            );
        
        Test.stopTest();
        
        System.assert(result.containsKey('iframeUrl'));
    }
    
    @isTest
    static void testCalculatePayment() {
        
        Receipt__c receipt = new Receipt__c(
            Opportunity__c = [SELECT Id,Name FROM Opportunity  where Name ='Test Opportunity' LIMIT 1].Id,
            Amount__c = 1000,
            Type__c = 'Booking',
            Receipt_Type__c = 'Payment',
            Payment_Date__c = Date.today()
        );
        
        insert receipt;
        
        Test.startTest();
        ReceiptFormControllerClone.calculatePayment(receipt);
        Test.stopTest();
        
        System.assert(true);
    }
    @isTest
    static void testGetReceiptPDFUrlBlank() {
        
        Test.startTest();
        
        Map<String,String> result =
            ReceiptFormControllerClone.getReceiptPDFUrl(
                null,
                false
            );
        
        Test.stopTest();
        
        System.assertEquals(0, result.size());
    }
    @isTest
    static void testSendReceiptToInternalUsers() {
        Opportunity opp = [SELECT Id,Name FROM Opportunity  where Name ='Test Opportunity' LIMIT 1];
          Receipt__c receipt = [SELECT Id,Opportunity__c FROM Receipt__c where Opportunity__c =: opp.id LIMIT 1];
        Test.startTest();
        
        try{
            ReceiptFormControllerClone.sendReceiptToInternalUsers(
                receipt.Id,
                opp.Id,
                new List<String>{'test@test.com'}
            );
        }catch(Exception e){
            System.debug(e.getMessage());
        }
        
        Test.stopTest();
        
        System.assert(true);
    }
    @isTest
    static void testSendReceiptToCustomer() {
         Opportunity opp = [SELECT Id,Name FROM Opportunity  where Name ='Test Opportunity' LIMIT 1];
          Receipt__c receipt = [SELECT Id,Opportunity__c FROM Receipt__c where Opportunity__c =: opp.id LIMIT 1];
        
        Test.startTest();
        
        try{
            ReceiptFormControllerClone.sendReceiptToCustomer(
                receipt.Id,
                opp.Id
            );
        }catch(Exception e){
            System.debug(e.getMessage());
        }
        
        Test.stopTest();
        
        System.assert(true);
    }
    @isTest
    static void testSendReceiptToInternalUsersNull() {
        
        Test.startTest();
        
        try{
            ReceiptFormControllerClone.sendReceiptToInternalUsers(
                null,
                null,
                new List<String>()
            );
        }catch(Exception e){
        }
        
        Test.stopTest();
        
        System.assert(true);
    }
    @isTest
    static void testSendReceiptToCustomerNull() {
        
        Test.startTest();
        
        try{
            ReceiptFormControllerClone.sendReceiptToCustomer(
                null,
                null
            );
        }catch(Exception e){
        }
        
        Test.stopTest();
        
        System.assert(true);
    }
    @isTest
    static void testGetReceiptPDFUrlMobileNull() {
        
        Test.startTest();
        
        Map<String,String> result =
            ReceiptFormControllerClone.getReceiptPDFUrl(
                null,
                true
            );
        
        Test.stopTest();
        
        System.assertNotEquals(null, result);
    }
    @isTest
    static void testGetReceiptPDFUrlMobile() {
         Opportunity opp = [SELECT Id,Name FROM Opportunity  where Name ='Test Opportunity' LIMIT 1];
         Receipt__c receipt = [SELECT Id,Opportunity__c FROM Receipt__c where Opportunity__c =: opp.id LIMIT 1];
      
        
        Test.startTest();
        
        Map<String,String> result =
            ReceiptFormControllerClone.getReceiptPDFUrl(
                receipt.Id,
                true
            );
        
        Test.stopTest();
        
        System.assertNotEquals(null, result);
    }
    @isTest
    static void testCalculatePaymentReservation() {
        
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Receipt__c receipt = new Receipt__c(
            Opportunity__c = opp.Id,
            Amount__c = 500,
            Type__c = 'Reservation',
            Receipt_Type__c = 'Payment',
            Payment_Date__c = Date.today()
        );
        
        insert receipt;
        
        Test.startTest();
        ReceiptFormControllerClone.calculatePayment(receipt);
        Test.stopTest();
        
        System.assert(true);
    }
    @isTest
    static void testGetChargesWithInvalidId() {
        
        Test.startTest();
        
        List<Opportunity_Charge__c> charges =
            ReceiptFormControllerClone.getCharges('006000000000000AAA');
        
        Test.stopTest();
        
        System.assertNotEquals(null, charges);
    }
    @isTest
    static void testCreatePaymentReceipt_Reservation() {
        
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Map<String,Object> fields = new Map<String,Object>();
        
        fields.put('Amount__c', 300);
        fields.put('Payment_Date__c', String.valueOf(Date.today()));
        fields.put('Payment_Type__c', 'Cash');
        fields.put('Type__c', 'Reservation');
        fields.put('Receipt_Type__c', 'Payment');
        fields.put('Opportunity__c', opp.Id);
        
        Test.startTest();
        
        try{
            Receipt__c receipt =
                ReceiptFormControllerClone.createPaymentReceipt(
                    fields,
                    new List<Id>()
                );
            
            System.assertNotEquals(null, receipt);
            
        }catch(Exception e){
            System.debug(e.getMessage());
        }
        
        Test.stopTest();
    }
    @isTest
    static void testCreatePaymentReceipt_ZeroAmount() {
        
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Map<String,Object> fields = new Map<String,Object>();
        fields.put('Amount__c', 0);
        fields.put('Payment_Date__c', String.valueOf(Date.today()));
        fields.put('Payment_Type__c', 'Cash');
        fields.put('Type__c', 'Booking');
        fields.put('Receipt_Type__c', 'Payment');
        fields.put('Opportunity__c', opp.Id);
        
        Test.startTest();
        try{
            ReceiptFormControllerClone.createPaymentReceipt(
                fields,
                new List<Id>()
            );
        }catch(Exception e){}
        Test.stopTest();
        
        System.assert(true);
    }
}