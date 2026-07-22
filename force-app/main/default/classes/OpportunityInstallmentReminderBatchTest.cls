@IsTest
public class OpportunityInstallmentReminderBatchTest {

    @TestSetup
    static void setupTestData() {

        insert new CRM_Admin_Assignment__c(
            Name = 'Last Assigned UserId',
            Last_Assigned_User__c = UserInfo.getUserId()
        );

        Account acc = new Account(
            Name = 'Test Account'
        );
        insert acc;

        Product2 unit = new Product2(
            Name = '100',
            IsActive = true
        );
        insert unit;

        Opportunity opp = new Opportunity(
            Name = 'Test Opportunity',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            AccountId = acc.Id,
            Primary_Email__c = 'test@example.com',
            Unit__c = unit.Id,
            CRM_Admin__c = UserInfo.getUserId()
        );
        insert opp;

        List<Installment__c> installments = new List<Installment__c>();

        // Email branch
        installments.add(new Installment__c(
            Name='Installment 0 Days',
            Opportunity__c=opp.Id,
            Grand_Total__c=1000,
            Amount_Paid__c=0,
            Due_Date__c=Date.today()
        ));

        installments.add(new Installment__c(
            Name='Installment 7 Days',
            Opportunity__c=opp.Id,
            Grand_Total__c=1000,
            Amount_Paid__c=0,
            Due_Date__c=Date.today().addDays(7)
        ));

        installments.add(new Installment__c(
            Name='Installment 37 Days',
            Opportunity__c=opp.Id,
            Grand_Total__c=1000,
            Amount_Paid__c=500,
            Due_Date__c=Date.today().addDays(37)
        ));

        installments.add(new Installment__c(
            Name = 'Installment 90 Days',
            Opportunity__c = opp.Id,
            Grand_Total__c=1000,
            Amount_Paid__c=700,
            Due_Date__c = Date.today().addDays(90)
        ));

        // Notification branch
        installments.add(new Installment__c(
            Name = 'Installment 7 Days',
            Opportunity__c = opp.Id,
            Grand_Total__c=1000,
            Amount_Paid__c=0,
            Due_Date__c = Date.today().addDays(7)
        ));

        installments.add(new Installment__c(
            Name = 'Installment 37 Days',
            Opportunity__c = opp.Id,
            Grand_Total__c=1000,
            Amount_Paid__c=300,
            Due_Date__c = Date.today().addDays(37)
        ));

        // Pause branch
        installments.add(new Installment__c(
            Name = 'Installment Paused',
            Opportunity__c = opp.Id,
            Grand_Total__c=1000,
            Amount_Paid__c=0,
            Due_Date__c = Date.today(),
            Pause_Installment__c = '0 Days'
        ));

        insert installments;

        try {
            Folder emailFolder = [
                SELECT Id
                FROM Folder
                WHERE Type = 'Email'
                LIMIT 1
            ];

            EmailTemplate et = new EmailTemplate(
                Name = 'Payment Reminder',
                DeveloperName = 'Payment_Reminder_Test',
                FolderId = emailFolder.Id,
                TemplateType = 'custom',
                Subject = 'Payment Reminder',
                HtmlValue =
                    '<html>' +
                    '{{{Installment__c.Remaining_Amount__c}}}' +
                    '{{{Installment__c.Opportunity__c}}}' +
                    '{{{Installment__c.Name}}}' +
                    '{{{Installment__c.Remainder_Date__c}}}' +
                    '</html>'
            );

            insert et;
        } catch (Exception e) {
            System.debug(e.getMessage());
        }
    }

    @IsTest
    static void testBatchExecution() {

        Test.startTest();

        Database.executeBatch(
            new OpportunityInstallmentReminderBatch(),
            200
        );
        
        Test.stopTest();
    }
    @IsTest
    static void testSchedulerExecution() {
        
        Test.startTest();
        
        String cronExp = '0 0 0 1 1 ? 2099';
        
        System.schedule(
            'Opportunity Installment Reminder Scheduler Test',
            cronExp,
            new OpportunityInstallmentReminderScheduler()
        );
        
        Test.stopTest();
        
        // Verify scheduler was created
        CronTrigger ct = [
            SELECT Id, CronJobDetail.Name, State
            FROM CronTrigger
            WHERE CronJobDetail.Name = 'Opportunity Installment Reminder Scheduler Test'
            LIMIT 1
        ];
        
        System.assertNotEquals(null, ct.Id);
    }

   
}