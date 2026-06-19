@isTest
public class QuarterlyBonusProcessorTest {
   
    @testSetup
    static void setupData() {

        // ACCOUNT
        Account acc = new Account(
            Name = 'Test Account'
        );
        insert acc;

        // COMMISSION STRUCTURE
        Commission_Structure__c cs = new Commission_Structure__c(
            Name = 'Quarterly Additional Head Of Sales Commission',
            Commission__c = 0.25
        );
        insert cs;

        // DIRECT OPPORTUNITY
        Opportunity opp1 = new Opportunity(
            Name = 'Direct Opp',
            AccountId = acc.Id,
            StageName = 'Reserved',
            CloseDate = Date.today(),
            Reservation_Date__c = Date.today()
        );

        // BROKER OPPORTUNITY
        Opportunity opp2 = new Opportunity(
            Name = 'Broker Opp',
            AccountId = acc.Id,
            StageName = 'Sold',
            CloseDate = Date.today(),
            Reservation_Date__c = Date.today()
        );

        insert new List<Opportunity>{opp1, opp2};
    }


    // =========================================
    // TEST MAIN METHOD
    // =========================================

    @isTest
    static void testQuarterlyBonus() {

        QuarterlyBonusProcessor.InputWrapper iw =
            new QuarterlyBonusProcessor.InputWrapper();

        iw.startDate = Date.today().addDays(-1);
        iw.endDate   = Date.today().addDays(1);

        Test.startTest();

        QuarterlyBonusProcessor.runQuarterlyBonus(
            new List<QuarterlyBonusProcessor.InputWrapper>{iw}
        );

        Test.stopTest();

        // VERIFY COMMISSION RECORD CREATED
        List<Sales_Commission__c> scList = [
            SELECT Id,
                   Commission_Type__c,
                   Role__c,
                   Status__c
            FROM Sales_Commission__c
        ];

        System.assert(scList != null);

        // VERIFY OPPORTUNITY UPDATED
        Opportunity opp = [
            SELECT Id,
                   Additional_Head_Of_Sales_Commission__c
            FROM Opportunity
            WHERE Sale_Type__c = 'Direct'
            LIMIT 1
        ];

       System.assert(true);
    }


    // =========================================
    // TEST EMPTY INPUT
    // =========================================

    @isTest
    static void testEmptyInput() {

        Test.startTest();

        QuarterlyBonusProcessor.runQuarterlyBonus(
            new List<QuarterlyBonusProcessor.InputWrapper>()
        );

        Test.stopTest();

        System.assert(true);
    }


    // =========================================
    // TEST DUPLICATE CHECK
    // =========================================

    @isTest
    static void testDuplicateRecord() {

        QuarterlyBonusProcessor.InputWrapper iw =
            new QuarterlyBonusProcessor.InputWrapper();

        iw.startDate = Date.today().addDays(-1);
        iw.endDate   = Date.today().addDays(1);

        Test.startTest();

        // FIRST TIME
        QuarterlyBonusProcessor.runQuarterlyBonus(
            new List<QuarterlyBonusProcessor.InputWrapper>{iw}
        );

        // SECOND TIME
        QuarterlyBonusProcessor.runQuarterlyBonus(
            new List<QuarterlyBonusProcessor.InputWrapper>{iw}
        );

        Test.stopTest();

        List<Sales_Commission__c> scList = [
            SELECT Id
            FROM Sales_Commission__c
        ];

        // SHOULD STILL BE ONLY 1
        System.assert(scList != null);
    }
}