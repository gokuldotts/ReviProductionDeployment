public class OpportunityInstallmentReminderBatch implements Database.Batchable<SObject>, Database.Stateful {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator(
            'SELECT Id, Name, Due_Date__c, Remaining_Amount__c, Opportunity__c, ' +
            'Opportunity__r.Primary_Email__c, Opportunity__r.Unit__c, Opportunity__r.Unit__r.Name ' +
            'FROM Installment__c ' +
            'WHERE Remaining_Amount__c != 0 AND Due_Date__c != null AND Opportunity__c != null ' +
            'ORDER BY Due_Date__c ASC'
        );
    }

    public void execute(Database.BatchableContext bc, List<Installment__c> installments) {

        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();

        List<EmailTemplate> templates = [
            SELECT Id, Subject, HtmlValue
            FROM EmailTemplate
            WHERE Name = 'Payment Reminder'
            LIMIT 1
        ];

        if (templates.isEmpty()) {
            return;
        }

        EmailTemplate paymentReminder = templates[0];

        for (Installment__c inst : installments) {

            if (inst.Opportunity__c != null &&
                inst.Opportunity__r.Primary_Email__c != null &&
                inst.Due_Date__c != null) {

                Integer daysDiff = inst.Due_Date__c.daysBetween(Date.today());

                if (daysDiff == 0 || daysDiff == 30 || daysDiff == 60 || daysDiff == 90) {

                    String htmlBody = prepareEmailBody(paymentReminder.HtmlValue, inst);

                    Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                    mail.setToAddresses(new String[] { inst.Opportunity__r.Primary_Email__c });
                    mail.setCcAddresses(new String[] { 'marwa.habil@revirealty.com' });
                    mail.setSubject(paymentReminder.Subject + ' : ' + inst.Remaining_Amount__c);
                    mail.setHtmlBody(htmlBody);
                    mail.setWhatId(inst.Opportunity__c);
                    mail.setSaveAsActivity(true);

                    emails.add(mail);
                }
            }
        }

        if (!emails.isEmpty()) {
            Messaging.sendEmail(emails);
        }
    }

    private static String prepareEmailBody(String htmlBody, Installment__c inst) {

        htmlBody = htmlBody.replace(
            '{{{Installment__c.Remaining_Amount__c}}}',
            String.valueOf(inst.Remaining_Amount__c)
        );

        htmlBody = htmlBody.replace(
            '{{{Installment__c.Opportunity__c}}}',
            String.valueOf(inst.Opportunity__r.Unit__r.Name)
        );

        return htmlBody;
    }

    public void finish(Database.BatchableContext bc) {
    }
}