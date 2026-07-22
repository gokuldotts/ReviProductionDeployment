@IsTest
public class PaymentPlanApprovalControllerTest {

    @TestSetup
    static void setupData() {

        Account acc = new Account(
            Name = 'Test Account'
        );
        insert acc;

        Opportunity opp = new Opportunity(
            Name = 'Test Opportunity',
            AccountId = acc.Id,
            StageName = 'Qualification',
            CloseDate = Date.today().addDays(30)
        );
        insert opp;

        Product2 unit = new Product2(
            Name = 'Unit 101',
            IsActive = true
        );
        insert unit;

        Payment_Plan__c plan = new Payment_Plan__c(
            Name = 'Test Payment Plan'
        );
        insert plan;

        Payment_Plan_Approval__c approval = new Payment_Plan_Approval__c(
            Opportunity__c = opp.Id,
            Unit__c = unit.Id,
            Payment_Plan__c = plan.Id,
            Approval_Status__c = 'Pending'
        );
        insert approval;
    }

    @IsTest
    static void testGetApprovalData() {

        Opportunity opp = [
            SELECT Id
            FROM Opportunity
            LIMIT 1
        ];

        Test.startTest();

        List<PaymentPlanApprovalController.ApprovalDataWrapper> result =
            PaymentPlanApprovalController.getApprovalData(opp.Id);

        Test.stopTest();

        System.assertNotEquals(null, result);
        System.assertEquals(1, result.size());

        PaymentPlanApprovalController.ApprovalDataWrapper wrap = result[0];

        System.assertEquals('Unit 101', wrap.unitName);
        System.assertEquals('Test Payment Plan', wrap.paymentPlan);
        System.assertEquals('Pending', wrap.status);
    }

    @IsTest
    static void testGetApprovalData_NoRecords() {

        Account acc = new Account(Name='Another Account');
        insert acc;

        Opportunity opp = new Opportunity(
            Name='No Approval Opp',
            AccountId=acc.Id,
            StageName='Qualification',
            CloseDate=Date.today().addDays(10)
        );
        insert opp;

        Test.startTest();

        List<PaymentPlanApprovalController.ApprovalDataWrapper> result =
            PaymentPlanApprovalController.getApprovalData(opp.Id);

        Test.stopTest();

        System.assertEquals(0, result.size());
    }
}