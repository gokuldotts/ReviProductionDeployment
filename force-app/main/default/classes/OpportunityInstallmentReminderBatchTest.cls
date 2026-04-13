@IsTest
public class OpportunityInstallmentReminderBatchTest {

    @TestSetup
    static void setupTestData() {

        insert new CRM_Admin_Assignment__c(
            Name = 'Last Assigned UserId',
            Last_Assigned_User__c = UserInfo.getUserId()
        );

        Product2 unit = new Product2(
            Name = 'Test Unit',
            IsActive = true
        );
        insert unit;

        Opportunity opp = new Opportunity(
            Name = 'Test Opportunity',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            Primary_Email__c = 'test@example.com',
            Unit__c = unit.Id 
        );
        insert opp;

        // ---------------- INSTALLMENTS ----------------
        List<Installment__c> installments = new List<Installment__c>{
            new Installment__c(
                Name='Installment 0 Days',
                Opportunity__c = opp.Id,
                Grand_Total__c = 1000,
                Amount_Paid__c = 0, 
                Due_Date__c = Date.today()
            ),
            new Installment__c(
                Name='Installment 30 Days',
                Opportunity__c = opp.Id,
                Grand_Total__c = 1000,
                Amount_Paid__c = 0,
                Due_Date__c = Date.today().addDays(-30)
            ),
            new Installment__c(
                Name='Installment 60 Days',
                Opportunity__c = opp.Id,
                Grand_Total__c = 1000,
                Amount_Paid__c = 0,
                Due_Date__c = Date.today().addDays(-60)
            ),
            new Installment__c(
                Name='Installment 90 Days',
                Opportunity__c = opp.Id,
                Grand_Total__c = 1000,
                Amount_Paid__c = 0,
                Due_Date__c = Date.today().addDays(-90)
            )
        };
        insert installments;

        User u = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];

        System.runAs(u) {
            insert new EmailTemplate(
                Name = 'Payment Reminder',
                DeveloperName = 'PaymentReminder',
                FolderId = UserInfo.getUserId(),
                HtmlValue = '<html>Amount {{{Installment__c.Remaining_Amount__c}}} Unit {{{Installment__c.Opportunity__c}}}</html>',
                Subject = 'Payment Reminder',
                TemplateType = 'custom'
            );
        }
    }

    @IsTest
    static void testOpportunityInstallmentReminderBatch() {

        Test.startTest();

        OpportunityInstallmentReminderBatch batch =
            new OpportunityInstallmentReminderBatch();

        Database.executeBatch(batch, 200);

        Test.stopTest();

        // Optional: Validate installments processed
        Integer count = [SELECT COUNT() FROM Installment__c];
        System.assertEquals(4, count);
    }
}