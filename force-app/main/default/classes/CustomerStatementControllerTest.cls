@isTest
public class CustomerStatementControllerTest {

    @testSetup
    static void setupTestData() {

        // ---------------- ACCOUNT ----------------
        RecordType accRt = [
            SELECT Id FROM RecordType WHERE SObjectType = 'Account' LIMIT 1
        ];

        Account acc = new Account(
            Name = 'Test Account',
            RecordTypeId = accRt.Id
        );
        insert acc;

        // ---------------- USER ----------------
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];

        User u = new User(
            FirstName='Test',
            LastName='User',
            Email='test@test.com',
            Username='test' + System.currentTimeMillis() + '@test.com',
            Alias='tst',
            TimeZoneSidKey='Asia/Kolkata',
            LocaleSidKey='en_US',
            EmailEncodingKey='UTF-8',
            LanguageLocaleKey='en_US',
            ProfileId=p.Id
        );
        insert u;

        // ---------------- CRM SETTING ----------------
        insert new CRM_Admin_Assignment__c(
            Name='Last Assigned UserId',
            Last_Assigned_User__c=u.Id
        );

        // ---------------- BASE OPPORTUNITY ----------------
        Opportunity opp = new Opportunity(
            Name='Base Opportunity',
            StageName='Prospecting',
            CloseDate=Date.today().addDays(10),
            AccountId=acc.Id,
            Booking_Due_Date__c=Date.today(),
            Booking_Amount__c=5000,
            Reservation_Date__c=Date.today().addDays(1)
        );
        insert opp;

        // ---------------- INSTALLMENT (Single case) ----------------
        insert new Installment__c(
            Name='Installment 1',
            Opportunity__c=opp.Id,
            Grand_Total__c=10000,
            Due_Date__c=Date.today().addDays(5),
            Sequence_Number__c=1
        );

        // ---------------- RECEIPTS ----------------
        insert new List<Receipt__c>{
            new Receipt__c(
                Opportunity__c=opp.Id,
                Amount__c=2000,
                Payment_Date__c=Date.today(),
                Type__c='Booking'
            ),
            new Receipt__c(
                Opportunity__c=opp.Id,
                Amount__c=1000,
                Payment_Date__c=Date.today().addDays(1),
                Type__c='Reservation'
            ),
            new Receipt__c(
                Opportunity__c=opp.Id,
                Amount__c=3000,
                Payment_Date__c=Date.today().addDays(6),
                Type__c='Installment'
            )
        };
    }

    @isTest
    static void testMoreThanOneInstallmentFlow() {
        
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        // ---------------- ADD SECOND INSTALLMENT ----------------
        insert new Installment__c(
            Name = 'Upon Handover',
            Opportunity__c = opp.Id,
            Grand_Total__c = 8000,
            Due_Date__c = Date.today().addDays(10),
            Sequence_Number__c = 2
        );

        insert new Receipt__c(
            Opportunity__c = opp.Id,
            Amount__c = 1500,
            Payment_Date__c = Date.today().addDays(2),
            Type__c = 'Charges'
        );
        
        // ---------------- EXECUTE CONTROLLER ----------------
        Test.setCurrentPage(Page.CustomerStatement);
        ApexPages.currentPage().getParameters().put('id', opp.Id);
        
        Test.startTest();
        CustomerStatementController ctrl = new CustomerStatementController();
        Test.stopTest();
        
        // ---------------- ASSERTIONS ----------------
        System.assert(ctrl.statementList.size() > 0);
        
        Boolean hasInstallment = false;
        Boolean hasCharge = false;
        
        for (CustomerStatementController.StatementWrapper row : ctrl.statementList) {
            
            if (row.particulars.contains('Installment')) hasInstallment = true;
            if (row.particulars == 'Charges Payment') hasCharge = true;
        }
        
        System.assert(hasInstallment, 'Installments should be covered');
        System.assert(hasCharge, 'Charges receipt should be covered');
        
        System.assertNotEquals(null, ctrl.finalBalance);
    }

    @isTest
    static void testNoInstallments() {

        Account acc = [SELECT Id FROM Account LIMIT 1];

        Opportunity opp = new Opportunity(
            Name='No Installment Opp',
            StageName='Prospecting',
            CloseDate=Date.today().addDays(10),
            AccountId=acc.Id
        );
        insert opp;

        insert new Receipt__c(
            Opportunity__c=opp.Id,
            Amount__c=2000,
            Payment_Date__c=Date.today(),
            Type__c='Booking'
        );

        Test.setCurrentPage(Page.CustomerStatement);
        ApexPages.currentPage().getParameters().put('id', opp.Id);

        Test.startTest();
        CustomerStatementController ctrl = new CustomerStatementController();
        Test.stopTest();

        System.assert(ctrl.statementList.size() > 0);
    }

    @isTest
    static void testSingleInstallment() {

        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setCurrentPage(Page.CustomerStatement);
        ApexPages.currentPage().getParameters().put('id', opp.Id);

        Test.startTest();
        CustomerStatementController ctrl = new CustomerStatementController();
        Test.stopTest();

        System.assert(ctrl.statementList.size() > 0);
    }

    @isTest
    static void testRunningBalance() {

        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setCurrentPage(Page.CustomerStatement);
        ApexPages.currentPage().getParameters().put('id', opp.Id);

        Test.startTest();
        CustomerStatementController ctrl = new CustomerStatementController();
        Test.stopTest();

        for (CustomerStatementController.StatementWrapper row : ctrl.statementList) {
            System.assertNotEquals(null, row.balance);
        }

        Integer lastIndex = ctrl.statementList.size() - 1;
        System.assertEquals(ctrl.finalBalance, ctrl.statementList[lastIndex].balance);
    }

    @isTest
    static void testWrapperCompare() {

        CustomerStatementController.StatementWrapper w1 =
            new CustomerStatementController.StatementWrapper(
                Date.today(), 'A', 100, 0, 1
            );

        CustomerStatementController.StatementWrapper w2 =
            new CustomerStatementController.StatementWrapper(
                Date.today().addDays(1), 'B', 200, 0, 2
            );

        System.assert(w1.compareTo(w2) != null);
    }
}