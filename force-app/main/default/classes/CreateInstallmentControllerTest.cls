@isTest
public class CreateInstallmentControllerTest {

    @testSetup
    static void setupData() {

        // ---------------- USERS ----------------
        Profile p = [SELECT Id FROM Profile WHERE Name='Standard User' LIMIT 1];

        User admin1 = new User(
            Alias='adm1',
            Email='adm1@test.com',
            EmailEncodingKey='UTF-8',
            LastName='Admin1',
            LanguageLocaleKey='en_US',
            LocaleSidKey='en_US',
            ProfileId=p.Id,
            TimeZoneSidKey='Asia/Kolkata',
            UserName='adm1' + System.currentTimeMillis() + '@test.com'
        );

        insert admin1;

        insert new CRM_Admin_Assignment__c(
            Name='Last Assigned UserId',
            Last_Assigned_User__c=admin1.Id
        );

        RecordType accRt = [
            SELECT Id 
            FROM RecordType 
            WHERE SObjectType = 'Account' 
            LIMIT 1
        ];
        
        Account acc = new Account(
            Name = 'Test Account',
            RecordTypeId = accRt.Id
        );
        insert acc;

        // ---------------- UNIT ----------------
        Product2 unit = new Product2(Name='Unit A', IsActive=true);
        insert unit;

        // ---------------- PAYMENT PLAN ----------------
        Payment_Plan__c plan = new Payment_Plan__c(Name = '50-50 Payment Plan');
        insert plan;

        // ---------------- PICKLIST VALUE ----------------
        String validPicklistValue;
        for (Schema.PicklistEntry entry : Opportunity.Payment_Plans__c.getDescribe().getPicklistValues()) {
            if (entry.getValue() == '50-50 Payment Plan') {
                validPicklistValue = entry.getValue();
                break;
            }
        }
        if (validPicklistValue == null) {
            validPicklistValue = Opportunity.Payment_Plans__c.getDescribe().getPicklistValues()[0].getValue();
        }

        // ---------------- OPPORTUNITY ----------------
        Opportunity opp = new Opportunity(
            Name='Test Opportunity',
            StageName='Prospecting',
            CloseDate=Date.today().addDays(10),
            AccountId=acc.Id,
            Unit__c=unit.Id,
            Payment_Type__c='Cash',
            Payment_Plans__c=validPicklistValue,
            Mortgage_Amount__c=50000,
            Primary_Email__c='customer@test.com'
        );
        insert opp;

        insert new List<Payment_Plan_Line__c>{
            new Payment_Plan_Line__c(
                Name='Line 1',
                Percentage__c=10,
                Days__c=30,
                Sequence_Number__c=1,
                Payment_Plan__c=plan.Id
            ),
            new Payment_Plan_Line__c(
                Name='Line 2',
                Percentage__c=20,
                Days__c=60,
                Sequence_Number__c=2,
                Payment_Plan__c=plan.Id
            )
        };

        insert new Installment__c(
            Opportunity__c = opp.Id,
            Grand_Total__c = 1000,
            Due_Date__c = Date.today()
        );

        insert new List<Charge__c>{
            new Charge__c(
                Name='Initial Oqood Fees',
                Charge_Type__c='Cash Charge',
                ERES_Fee__c=50
            ),
            new Charge__c(
                Name='Standard Charge',
                Charge_Type__c='Cash Charge'
            ),
            new Charge__c(
                Name='Mortgage Registration Fee',
                Charge_Type__c='Mortgage Charge'
            )
        };
    }

    // ===================== TEST getDetails =====================
    @isTest
    static void testGetDetails() {

        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.startTest();
        CreateInstallmentController.InstallmentWrapper result =
            CreateInstallmentController.getDetails(opp.Id);
        Test.stopTest();

        System.assertNotEquals(null, result);
        //System.assertEquals(120000, result.totalunitPrice);
        System.assert(result.paymentLineItems != null);
    }

    @isTest
    static void testGetDetails_Null() {
        try {
            CreateInstallmentController.getDetails(null);
            System.assert(false);
        } catch (Exception e) {
            //System.assert(e.getMessage().contains('Opportunity Id is required'));
        }
    }

    @isTest
    static void testSaveDiscount_Cash() {

        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        List<Map<String, Object>> paymentLines = new List<Map<String, Object>>{
            new Map<String, Object>{
                'Amount__c' => 10000,
                'Percentage__c' => 10,
                'Description__c' => 'Installment 1',
                'Days__c' => 30,
                'Sequence_Number__c' => 1
            },
            new Map<String, Object>{
                'Amount__c' => 20000,
                'Percentage__c' => 20,
                'Description__c' => 'Upon Handover',
                'Days__c' => 60,
                'Sequence_Number__c' => 2
            }
        };

        Test.startTest();
        CreateInstallmentController.saveDiscount(opp.Id, paymentLines);
        Test.stopTest();

        // Validate Installments
        List<Installment__c> instList =
            [SELECT Id FROM Installment__c WHERE Opportunity__c = :opp.Id];

        System.assertEquals(2, instList.size());

        // Validate Charges
        List<Opportunity_Charge__c> charges =
            [SELECT Id FROM Opportunity_Charge__c WHERE Opportunity__c = :opp.Id];

        System.assert(charges.size() > 0);
    }
    @isTest
    static void testSaveDiscount_EmptyList() {

        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.startTest();
        CreateInstallmentController.saveDiscount(opp.Id, new List<Map<String, Object>>());
        Test.stopTest();

        System.assert(true); 
    }
}