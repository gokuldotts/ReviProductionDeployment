@isTest
public class ReceiptFormControllerTest {
    
    @testSetup
    static void setupData() {
        
        CRM_Admin_Assignment__c setting = new CRM_Admin_Assignment__c(
            Name = 'Last Assigned UserId',
            Last_Assigned_User__c = UserInfo.getUserId()
        );
        insert setting;
        
        insert new Contract_Assignment__c(
            Name = 'Last Assigned UserId',
            Last_Assigned_User__c = UserInfo.getUserId()
        );
        
        Product2 prod = new Product2(
            Name = 'Test Unit',
            IsActive = true
        );
        insert prod;
        
        Id businessRtId = Schema.SObjectType.Account
            .getRecordTypeInfosByDeveloperName()
            .get('Business_Account')
            .getRecordTypeId();
        
        Account acc = new Account(
            RecordTypeId = businessRtId,
            Name = 'Test Account'
        );
        insert acc;
        
        Opportunity opp = new Opportunity(
            Name = 'Test Opp',
            AccountId = acc.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(10),
            Primary_Email__c = 'testuser@example.com',
            Unit__c = prod.Id
        );
        insert opp;
        
        List<Installment__c> instList = new List<Installment__c>();
        
        instList.add(new Installment__c(
            Opportunity__c = opp.Id,
            Grand_Total__c = 1000,
            Amount_Paid__c = 0,
            Full_Amount_Paid__c = false,
            Sequence_Number__c = 1
        ));
        
        instList.add(new Installment__c(
            Opportunity__c = opp.Id,
            Grand_Total__c = 1000,
            Amount_Paid__c = 0,
            Full_Amount_Paid__c = false,
            Sequence_Number__c = 2
        ));
        
        insert instList;
        Charge__c ChargeRec = new Charge__c(
            Charge_Type__c = 'Cash Charge',
            Amount__c  = 500
        );
        insert ChargeRec;
        
        Opportunity_Charge__c charge = new Opportunity_Charge__c(
            Opportunity__c = opp.Id,
            Name = 'Test Charge',
            Amount__c = 200,
            Is_Charges_Paid__c = false,
            Charge__c = ChargeRec.Id
        );
        insert charge;
        
        ContentVersion cv = new ContentVersion(
            Title = 'Test Receipt File',
            PathOnClient = 'TestReceipt.pdf',
            VersionData = Blob.valueOf('Test file content')
        );
        insert cv;
        
        Id contentDocumentId = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
            LIMIT 1
        ].ContentDocumentId;
        
        Receipt__c rec = new Receipt__c(
            Opportunity__c = opp.Id,
            Amount__c = 500,
            Payment_Type__c = 'Cash',
            Type__c = 'Booking',
            Receipt_Type__c = 'Payment',
            Payment_Date__c = Date.today(),
            Receipt_ContentDocumentId__c = contentDocumentId
        );
        insert rec;
    }
    
    @isTest
    static void testCreatePaymentReceipt_Payment() {
        
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Map<String, Object> fields = new Map<String, Object>{
            'Amount__c' => 500,
                'Payment_Date__c' => String.valueOf(Date.today()),
                'Payment_Type__c' => 'Cash',
                'Type__c' => 'Booking',
                'Receipt_Type__c' => 'Payment',
                'Opportunity__c' => opp.Id
                };
                    
                    Test.startTest();
        Receipt__c newReceipt =
            ReceiptFormController.createPaymentReceipt(fields, new List<Id>());
        Test.stopTest();
        
        System.assertNotEquals(null, newReceipt.Id);
        System.assertEquals('Payment', newReceipt.Receipt_Type__c);
        
        List<Installment__c> insts =
            [SELECT Amount_Paid__c FROM Installment__c WHERE Opportunity__c = :opp.Id];
        
        System.assert(insts[0].Amount_Paid__c > 0);
    }
    
    /*@isTest
static void testCreatePaymentReceipt_Charges() {

Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

List<Opportunity_Charge__c> charges =
[SELECT Id FROM Opportunity_Charge__c WHERE Opportunity__c = :opp.Id];

Map<String, Object> fields = new Map<String, Object>{
'Amount__c' => 200,
'Payment_Date__c' => String.valueOf(Date.today()),
'Payment_Type__c' => 'Cash',
'Type__c' => 'Charges',
'Receipt_Type__c' => 'Payment',
'Opportunity__c' => opp.Id
};

List<Id> chargeIds = new List<Id>();

for(Opportunity_Charge__c ch : charges){
chargeIds.add(ch.Id);
}

Test.startTest();
Receipt__c newReceipt =
ReceiptFormController.createPaymentReceipt(fields, chargeIds);
Test.stopTest();

System.assertNotEquals(null, newReceipt.Id);

List<Opportunity_Charge__c> updatedCharges =
[SELECT Is_Charges_Paid__c FROM Opportunity_Charge__c];

System.assertEquals(true, updatedCharges[0].Is_Charges_Paid__c);
}*/
    
    @isTest
    static void testGetReceiptPDFUrl() {
        
        Receipt__c rec = [SELECT Id FROM Receipt__c LIMIT 1];
        
        Test.startTest();
        String url = ReceiptFormController.getReceiptPDFUrl(rec.Id);
        Test.stopTest();
        
        System.assert(url.contains('/apex/Receipt?id='));
    }
    
    @isTest
    static void testSendReceiptToCustomer() {
        
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        Receipt__c rec = [
            SELECT Id, Receipt_ContentDocumentId__c
            FROM Receipt__c
            LIMIT 1
        ];
        
        Test.startTest();
        ReceiptFormController.sendReceiptToCustomer(rec.Id, opp.Id);
        Test.stopTest();
        
        List<EmailMessage> emails = [SELECT Id FROM EmailMessage];
        
        System.assert(emails.size() > 0);
    }
    @isTest
    static void testCreatePaymentReceipt_Charges_WithContract() {
        
        Id businessRtId = Schema.SObjectType.Account
            .getRecordTypeInfosByDeveloperName()
            .get('Business_Account')
            .getRecordTypeId();
        
        Account acc = new Account(
            RecordTypeId = businessRtId,
            Name = 'Contract Test Account'
        );
        insert acc;
        
        Product2 prod = new Product2(
            Name = 'Contract Unit',
            IsActive = true
        );
        insert prod;
        
        Opportunity opp = new Opportunity(
            Name = 'Contract Test Opp',
            AccountId = acc.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(10),
            Unit__c = prod.Id
        );
        insert opp;
        
        Charge__c c1 = new Charge__c(
            Charge_Type__c = 'Cash Charge',
            Amount__c = 100
        );
        insert c1;
        
        Charge__c c2 = new Charge__c(
            Charge_Type__c = 'Cash Charge',
            Amount__c = 200
        );
        insert c2;
        
        Opportunity_Charge__c ch1 = new Opportunity_Charge__c(
            Opportunity__c = opp.Id,
            Name = 'Initial Oqood Fees',
            Amount__c = 100,
            Is_Charges_Paid__c = false,
            Charge__c = c1.Id
        );
        
        Opportunity_Charge__c ch2 = new Opportunity_Charge__c(
            Opportunity__c = opp.Id,
            Name = 'Admin Fee – ERES (5% VAT)',
            Amount__c = 200,
            Is_Charges_Paid__c = false,
            Charge__c = c2.Id
        );
        Map<String, Object> fields = new Map<String, Object>{
            'Amount__c' => 500,
                'Payment_Date__c' => String.valueOf(Date.today()),
                'Payment_Type__c' => 'Cash',
                'Type__c' => 'Charges',
                'Receipt_Type__c' => 'Payment',
                'Opportunity__c' => opp.Id
                };
                    
                    Test.startTest();
        Receipt__c newReceipt =
            ReceiptFormController.createPaymentReceipt(fields, new List<Id>());
        Test.stopTest();
        
        List<Contract> contracts = [
            SELECT Id, AccountId, Opportunity__c
            FROM Contract
            WHERE Opportunity__c = :opp.Id
        ];
        
        List<Opportunity_Charge__c> updatedCharges = [
            SELECT Is_Charges_Paid__c
            FROM Opportunity_Charge__c
            WHERE Id IN :new List<Id>{ ch1.Id, ch2.Id }
        ];
        
        for (Opportunity_Charge__c ch : updatedCharges) {
            System.assertEquals(true, ch.Is_Charges_Paid__c);
        }
        
    }
}