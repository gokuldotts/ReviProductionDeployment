@isTest
public class SalesOfferPDFControllerTest {

    @testSetup
    static void setupData() {

        // ---- Project ----
        Project__c project = new Project__c(
            Name = 'Test Project'
        );
        insert project;

        // ---- Building ----
        Building__c building = new Building__c(
            Name = 'Test Building',
            Project__c = project.Id
        );
        insert building;

        // ---- Unit (Product2) ----
        Product2 unit = new Product2(
            Name = 'Test Unit',
            Family = 'Residential',
            IsActive = true,
            Project__c = project.Id,
            Building__c = building.Id,
            Unit_Plan__c = 'https://drive.google.com/d/ABC123/view',
            Floor__c = '5'
        );
        insert unit;

        // ---- Opportunity linked to Unit ----
        Opportunity opp = new Opportunity(
            Name = 'Test Opportunity',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            Unit__c = unit.Id
        );
        insert opp;

        // ---- Discount ----
        Discount__c disc = new Discount__c(
            Opportunity__c = opp.Id,
            Discount_Amount__c = 10000,
            Unit_Market_Price__c = 500000,
            Unit_Market_Price_After_Discount__c = 490000
        );
        insert disc;

        // ---- Payment Plan ----
        Payment_Plan__c plan = new Payment_Plan__c(
            Name = 'Test Payment Plan'
        );
        insert plan;

        // ---- Payment Plan Lines ----
        List<Payment_Plan_Line__c> lines = new List<Payment_Plan_Line__c>{
            new Payment_Plan_Line__c(
                Name = 'Line 1',
                Percentage__c = 10,
                Days__c = 30,
                Sequence_Number__c = 1,
                Payment_Plan__c = plan.Id
            ),
            new Payment_Plan_Line__c(
                Name = 'Line 2',
                Percentage__c = 20,
                Days__c = 60,
                Sequence_Number__c = 2,
                Payment_Plan__c = plan.Id
            )
        };
        insert lines;
    }

    @isTest
    static void testControllerWithParams() {

        Payment_Plan__c plan = [SELECT Id FROM Payment_Plan__c LIMIT 1];
        Product2 unit = [SELECT Id FROM Product2 LIMIT 1];

        PageReference pageRef = Page.SalesOfferPDF;
        pageRef.getParameters().put('id', plan.Id);
        pageRef.getParameters().put('unit', unit.Id);
        Test.setCurrentPage(pageRef);

        Test.startTest();
        SalesOfferPDFController ctrl = new SalesOfferPDFController();
        Test.stopTest();

        // ---- Assertions ----
        System.assertNotEquals(null, ctrl.paymentPlans);
        System.assertEquals(1, ctrl.paymentPlans.size());

        System.assert(ctrl.paymentPlanLinesMap.containsKey(plan.Id));
        System.assertEquals(2, ctrl.paymentPlanLinesMap.get(plan.Id).size());

        System.assertNotEquals(null, ctrl.unit);
        System.assertNotEquals(null, ctrl.projectName);

        System.assertNotEquals(null, ctrl.opp);
        System.assertNotEquals(null, ctrl.discounts);
        System.assertEquals(1, ctrl.discounts.size());

        System.assertNotEquals(null, ctrl.bannerImage);
    }

    @isTest
    static void testControllerWithoutParams() {

        PageReference pageRef = Page.SalesOfferPDF;
        Test.setCurrentPage(pageRef);

        Test.startTest();
        SalesOfferPDFController ctrl = new SalesOfferPDFController();
        Test.stopTest();

        System.assertEquals(0, ctrl.paymentPlans.size());
        System.assertEquals(true, ctrl.paymentPlanLinesMap.isEmpty());
        System.assertEquals(null, ctrl.unit);
        System.assertEquals(null, ctrl.projectName);
    }
}