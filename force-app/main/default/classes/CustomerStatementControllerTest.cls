@isTest
public class CustomerStatementControllerTest {

    @testSetup
    static void setupTestData() {

        Account acc = new Account(Name = 'Test Account');
        insert acc;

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

        insert new CRM_Admin_Assignment__c(
            Name='Last Assigned UserId',
            Last_Assigned_User__c=u.Id
        );

        // ✅ FIX: Removed Reservation_Amount__c (NOT WRITABLE FIELD)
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

        insert new Installment__c(
            Name='Installment 1',
            Opportunity__c=opp.Id,
            Grand_Total__c=10000,
            Due_Date__c=Date.today().addDays(5),
            Sequence_Number__c=1
        );

        insert new Receipt__c(
            Opportunity__c=opp.Id,
            Amount__c=2000,
            Payment_Date__c=Date.today(),
            Type__c='Booking'
        );
    }

    // ---------------- MAIN FLOW ----------------
    @isTest
    static void testConstructorFlow() {

        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setCurrentPage(Page.CustomerStatement);
        ApexPages.currentPage().getParameters().put('id', opp.Id);

        Test.startTest();
        CustomerStatementController ctrl = new CustomerStatementController();
        Test.stopTest();

        System.assert(ctrl.statementList != null);
        System.assert(ctrl.finalBalance != null);
        System.assert(ctrl.totalReceivable >= 0);
    }

    // ---------------- SEARCH ----------------
    @isTest
    static void testGetOpportunityRecords() {

        List<CustomerStatementController.OpportunityWrapper> result =
            CustomerStatementController.getOpportunityRecords('Base');

        System.assert(result.size() > 0);
    }

    // ---------------- PDF GENERATION ----------------
    @isTest
    static void testGenerateAndSavePDF() {

        Opportunity opp = [SELECT Id, Name FROM Opportunity LIMIT 1];

        Test.startTest();
        Map<String, String> res =
            CustomerStatementController.generateAndSavePDF(opp.Id, opp.Name);
        Test.stopTest();

        System.assert(res.containsKey('contentVersionId'));
        System.assert(res.containsKey('contentDocumentId'));
        System.assert(res.containsKey('publicUrl'));
    }

    // ---------------- DELETE FILE ----------------
    @isTest
    static void testDeleteFile() {

        ContentVersion cv = new ContentVersion(
            Title = 'Test File',
            PathOnClient = 'Test.pdf',
            VersionData = Blob.valueOf('Test Data')
        );
        insert cv;

        cv = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];

        Test.startTest();
        CustomerStatementController.deleteFile(cv.ContentDocumentId);
        Test.stopTest();

        System.assertEquals(
            0,
            [SELECT count() FROM ContentDocument WHERE Id = :cv.ContentDocumentId]
        );
    }

    // ---------------- BALANCE CHECK ----------------
    @isTest
    static void testBalanceCalculation() {

        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.setCurrentPage(Page.CustomerStatement);
        ApexPages.currentPage().getParameters().put('id', opp.Id);

        Test.startTest();
        CustomerStatementController ctrl = new CustomerStatementController();
        Test.stopTest();

        System.assertEquals(
            ctrl.finalBalance,
            ctrl.statementList[ctrl.statementList.size()-1].balance
        );
    }
    @isTest
static void testChargesAndInstallmentsFlow() {

    Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

    insert new Opportunity_Charge__c(
        Opportunity__c = opp.Id,
        Amount__c = 1500,
        Is_Charges_Paid__c = true
    );

    insert new Receipt__c(
        Opportunity__c = opp.Id,
        Amount__c = 500,
        Payment_Date__c = Date.today(),
        Type__c = 'Charges'
    );

    Test.setCurrentPage(Page.CustomerStatement);
    ApexPages.currentPage().getParameters().put('id', opp.Id);

    Test.startTest();
    CustomerStatementController ctrl = new CustomerStatementController();
    Test.stopTest();

    Boolean foundCharge = false;

    for(CustomerStatementController.StatementWrapper sw : ctrl.statementList) {
        if(sw.particulars == 'Charges Payment') {
            foundCharge = true;
        }
    }

    System.assert(foundCharge);
}
    @isTest
static void testNoInstallmentsEdgeCase() {

    Account acc = [SELECT Id FROM Account LIMIT 1];

    Opportunity opp = new Opportunity(
        Name='Edge Case Opp',
        StageName='Prospecting',
        CloseDate=Date.today(),
        AccountId=acc.Id
    );
    insert opp;

    Test.setCurrentPage(Page.CustomerStatement);
    ApexPages.currentPage().getParameters().put('id', opp.Id);

    Test.startTest();
    CustomerStatementController ctrl = new CustomerStatementController();
    Test.stopTest();

    System.assert(ctrl.statementList.size() > 0);
}
    @isTest
static void testDownloadPdfHeaderBranch() {

    Opportunity opp = [SELECT Id, Name FROM Opportunity LIMIT 1];

    Test.setCurrentPage(Page.CustomerStatement);
    ApexPages.currentPage().getParameters().put('id', opp.Id);
    ApexPages.currentPage().getParameters().put('download', 'true');

    Test.startTest();
    CustomerStatementController ctrl = new CustomerStatementController();
    Test.stopTest();

    System.assert(ctrl.statementList != null);
}
    @isTest
static void testGetOpportunityRecords_AllBranches() {

    // NULL branch
    CustomerStatementController.getOpportunityRecords(null);

    // EMPTY string branch
    CustomerStatementController.getOpportunityRecords('');

    // Unit number OR branch
    CustomerStatementController.getOpportunityRecords('123');
}
    @isTest
static void testHandoverInstallmentBranch() {

    Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

    insert new Installment__c(
        Name = 'Handover Installment',
        Opportunity__c = opp.Id,
        Grand_Total__c = 9000,
        Due_Date__c = Date.today().addDays(10),
        Sequence_Number__c = 2
    );

    Test.setCurrentPage(Page.CustomerStatement);
    ApexPages.currentPage().getParameters().put('id', opp.Id);

    Test.startTest();
    CustomerStatementController ctrl = new CustomerStatementController();
    Test.stopTest();

    Boolean found = false;

    for(CustomerStatementController.StatementWrapper sw : ctrl.statementList) {
        if(sw.priority == 8) {
            found = true;
        }
    }

    System.assert(found, 'Handover branch not covered');
}
    @isTest
static void testZeroInstallmentBranchAndFirstLogic() {

    Account acc = [SELECT Id FROM Account LIMIT 1];

    // Create Opportunity WITHOUT booking/reservation influence
    Opportunity opp = new Opportunity(
        Name='Zero Installment Opp',
        StageName='Prospecting',
        CloseDate=Date.today(),
        AccountId=acc.Id
    );
    insert opp;

    // NO Installment inserted → forces installCount == 0 branch
    insert new Receipt__c(
        Opportunity__c = opp.Id,
        Amount__c = 1000,
        Payment_Date__c = Date.today(),
        Type__c = 'Booking'
    );

    insert new Receipt__c(
        Opportunity__c = opp.Id,
        Amount__c = 500,
        Payment_Date__c = Date.today(),
        Type__c = 'Reservation'
    );

    Test.setCurrentPage(Page.CustomerStatement);
    ApexPages.currentPage().getParameters().put('id', opp.Id);

    Test.startTest();
    CustomerStatementController ctrl = new CustomerStatementController();
    Test.stopTest();

    System.assert(ctrl.statementList.size() > 0);
}
}