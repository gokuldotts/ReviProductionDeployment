@IsTest
public class MonthlyBonusProcessorTest {

    @testSetup
    static void setupData() {

        Profile salesAgentProfile = [
            SELECT Id
            FROM Profile
            WHERE Name = 'Sales Agent'
            LIMIT 1
        ];
        Product2 unit = new Product2(
            Name = 'Unit 102',
            IsActive = true,
            BALCONY_AREA_SQ_FT__c = 100,
            FLAT_AREA_SQ_FT__c = 900,
            Market_Price_Per_SQ_FT__c = 3500
        );
        insert unit;

        User salesAgent = new User(
            FirstName = 'Test',
            LastName = 'Agent',
            Alias = 'tagt',
            Email = 'agent@test.com',
            Username = 'agent' + System.currentTimeMillis() + '@test.com',
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = salesAgentProfile.Id
        );
        insert salesAgent;

        Account acc = new Account(
            Name = 'Bonus Test Account'
        );
        insert acc;

        List<Commission_Structure__c> structures = new List<Commission_Structure__c>();

        structures.add(
            new Commission_Structure__c(
                Name = 'Monthly Bonus 3M',
                Target__c = 3000000,
                Bonus_Amount__c = 10000
            )
        );

        structures.add(
            new Commission_Structure__c(
                Name = 'Monthly Bonus 5M',
                Target__c = 5000000,
                Bonus_Amount__c = 5000
            )
        );

        structures.add(
            new Commission_Structure__c(
                Name = 'Monthly Bonus 7M',
                Target__c = 7000000,
                Bonus_Amount__c = 3000
            )
        );

        insert structures;

        List<Opportunity> opps = new List<Opportunity>();

        opps.add(
            new Opportunity(
                Name = 'Opp 1',
                AccountId = acc.Id,
                StageName = 'Reserved',
                CloseDate = Date.today(),
                Reservation_Date__c = Date.today(),
                OwnerId = salesAgent.Id,
                Sales_Agent__c = salesAgent.Id,
                Unit__c = unit.Id
            )
        );

        opps.add(
            new Opportunity(
                Name = 'Opp 2',
                AccountId = acc.Id,
                StageName = 'Sold',
                CloseDate = Date.today(),
                Reservation_Date__c = Date.today(),
                OwnerId = salesAgent.Id,
                Sales_Agent__c = salesAgent.Id,
                Unit__c = unit.Id
            )
        );

        insert opps;
    }

    @IsTest
    static void testBonusCalculation() {

        MonthlyBonusProcessor.InputWrapper input =
            new MonthlyBonusProcessor.InputWrapper();

        input.startDate = Date.today().addDays(-1);
        input.endDate = Date.today().addDays(1);

        Test.startTest();

        MonthlyBonusProcessor.runBonusCalculation(
            new List<MonthlyBonusProcessor.InputWrapper>{ input }
        );

        Test.stopTest();
    }

    @IsTest
    static void testDuplicateExecution() {

        MonthlyBonusProcessor.InputWrapper input =
            new MonthlyBonusProcessor.InputWrapper();

        input.startDate = Date.today().addDays(-1);
        input.endDate = Date.today().addDays(1);

        Test.startTest();

        MonthlyBonusProcessor.runBonusCalculation(
            new List<MonthlyBonusProcessor.InputWrapper>{ input }
        );

        MonthlyBonusProcessor.runBonusCalculation(
            new List<MonthlyBonusProcessor.InputWrapper>{ input }
        );

        Test.stopTest();
    }

    @IsTest
    static void testNoInput() {

        Test.startTest();

        MonthlyBonusProcessor.runBonusCalculation(
            new List<MonthlyBonusProcessor.InputWrapper>()
        );

        Test.stopTest();
    }

    @IsTest
    static void testNullInput() {

        Test.startTest();

        MonthlyBonusProcessor.runBonusCalculation(null);

        Test.stopTest();
    }

    @IsTest
    static void testNoOpportunityFound() {

        MonthlyBonusProcessor.InputWrapper input =
            new MonthlyBonusProcessor.InputWrapper();

        input.startDate = Date.today().addYears(-10);
        input.endDate = Date.today().addYears(-9);

        Test.startTest();

        MonthlyBonusProcessor.runBonusCalculation(
            new List<MonthlyBonusProcessor.InputWrapper>{ input }
        );

        Test.stopTest();
    }
}