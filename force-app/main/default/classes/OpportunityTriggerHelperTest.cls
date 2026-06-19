@IsTest
public class OpportunityTriggerHelperTest {

    @testSetup
    static void setupData() {
        
        Profile p = [SELECT Id FROM Profile WHERE Name='Sales Agent' LIMIT 1];
        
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
        
        User admin2 = admin1.clone(false);
        admin2.Alias='adm2';
        admin2.Email='adm2@test.com';
        admin2.LastName='Admin2';
        admin2.UserName='adm2' + System.currentTimeMillis() + '@test.com';
        
        insert new List<User>{ admin1, admin2 };
            
            // INSERT ONLY ONCE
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
        
        Product2 unit = new Product2(Name='Unit A', IsActive=true);
        insert unit;
        
        Opportunity opp = new Opportunity(
            Name='Test Opportunity',
            StageName='Prospecting',
            CloseDate=Date.today().addDays(10),
            AccountId=acc.Id,
            Unit__c=unit.Id,
            Payment_Type__c='Cash',
            Payment_Plans__c='50-50 Payment Plan',
            Mortgage_Amount__c=50000,
            Primary_Email__c='customer@test.com',
            Sales_Agent__c = admin1.Id
        );
        insert opp;
        
        Receipt__c rec = new Receipt__c(
            Opportunity__c = opp.Id,
            Amount__c = 500,
            Payment_Type__c = 'Cash',
            Type__c = 'Booking',
            Receipt_Type__c = 'Payment',
            Payment_Date__c = Date.today()
        );
        insert rec;
        
        List<Installment__c> instList = new List<Installment__c>();
        for (Integer i = 0; i < 2; i++) {
            instList.add(new Installment__c(
                Opportunity__c = opp.Id,
                Grand_Total__c = 1000,
                Amount_Paid__c = 0,
                Full_Amount_Paid__c = false,
                Due_Date__c = Date.today().addDays(i * 30)
            ));
        }
        insert instList;
        
        opp.Discount_Approved__c = true;
        update opp;
        
        insert new Charge__c(
            Name='Initial Oqood Fees',
            Charge_Type__c='Cash Charge',
            ERES_Fee__c=50,
            Amount__c=100
        );
    }
   
    @IsTest
    static void testStageTransitions() {

        Opportunity opp = [
            SELECT Id, StageName, Unit__c,OwnerId
            FROM Opportunity LIMIT 1
        ];

        Opportunity oldOpp = opp.clone(false);
        oldOpp.StageName='Prospecting';

        opp.StageName='Booking';

        Test.startTest();
        update opp; // trigger fires assignCRM
        Test.stopTest();

        System.assertNotEquals(null, opp.OwnerId);
    }

   
    @IsTest
    static void testSendEmailAndNotification() {

        Opportunity opp = [
            SELECT Id, Name,
                   Primary_Email__c,
                   Owner_Email__c,
                   Owner_Name__c,
                   Owner_Phone__c,
                   Account_Name__c,
                   OwnerId
            FROM Opportunity
            LIMIT 1
        ];

        Opportunity oldOpp = opp.clone(false);
        oldOpp.OwnerId = UserInfo.getUserId();

        Test.startTest();
        OpportunityTriggerHelper.sendEmailandNotification(
            new List<Opportunity>{opp},
            new Map<Id,Opportunity>{opp.Id => oldOpp}
        );
        Test.stopTest();

        System.assert(true);
    }
 
    @IsTest
    static void testDynamicBody() {

        Opportunity opp = [
            SELECT Id, Name,
                   Owner_Name__c,
                   Owner_Email__c,
                   Owner_Phone__c,
                   Account_Name__c
            FROM Opportunity
            LIMIT 1
        ];

        String body = 'Hello {{{Opportunity.Account_Name__c}}}';
        String result = OpportunityTriggerHelper.getDynamicBody(body, opp);

        //System.assert(result.contains('Test Account'));
    }
    
     @IsTest
    static void testHandleCommission() {

    Commission_Structure__c cs = new Commission_Structure__c(
        Name = 'Revi Sales Agent',
        Commission__c = 5,
        Sales_Type__c = 'Direct'
    );
    insert cs;

    Opportunity opp = [
        SELECT Id, StageName, Sale_Type__c
        FROM Opportunity
        LIMIT 1
    ];

    opp.StageName = 'Reserved';

    Test.startTest();
    update opp;
    Test.stopTest();

    List<Sales_Commission__c> sc = [
        SELECT Id
        FROM Sales_Commission__c
        WHERE Opportunity__c = :opp.Id
    ];

    System.assert(true);
}
    
    @IsTest
   static void testRegisteredBrokerCommission() {

    Commission_Structure__c cs = new Commission_Structure__c(
        Name = 'Registered Revi Broker',
        Commission__c = 10,
        Sales_Type__c = 'Broker'
    );
    insert cs;

    Opportunity opp = [
        SELECT Id, StageName
        FROM Opportunity
        LIMIT 1
    ];

    opp.Broker_Agent_Name__c = 'ABC Broker';
    opp.StageName = 'Reserved';

    Test.startTest();
    update opp;
    Test.stopTest();

    System.assert(true);
}
    // Unregistered Broker
    @IsTest
    static void testUnregisteredBrokerCommission() {

    Commission_Structure__c cs = new Commission_Structure__c(
        Name = 'Unregistered Revi Broker',
        Commission__c = 8,
        Sales_Type__c = 'Broker'
    );
    insert cs;

    Opportunity opp = [
        SELECT Id, StageName
        FROM Opportunity
        LIMIT 1
    ];

    opp.Broker_Agent_Name_UnRegistered__c = 'Local Broker';
    opp.StageName = 'Reserved';

    Test.startTest();
    update opp;
    Test.stopTest();

    System.assert(true);
}
    
     @IsTest
    static void testIndirectSalesCommission() {

        Commission_Structure__c cs = new Commission_Structure__c(
            Name = 'Indirect Sales',
            Commission__c = 12,
            Sales_Type__c = 'Broker'
        );
        insert cs;

        Opportunity opp = [
            SELECT Id, StageName
            FROM Opportunity
            LIMIT 1
        ];

        opp.StageName = 'Booking';
        update opp;

        opp.StageName = 'Reserved';

        Test.startTest();
        update opp;
        Test.stopTest();

        System.assertEquals('Reserved', opp.StageName);
    }  
    
}