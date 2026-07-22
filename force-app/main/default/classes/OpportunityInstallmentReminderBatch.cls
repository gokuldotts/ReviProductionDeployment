public class OpportunityInstallmentReminderBatch implements Database.Batchable<SObject>, Database.Stateful {
    
    public Database.QueryLocator start(Database.BatchableContext bc) {
    return Database.getQueryLocator(
    'SELECT Id, Name, Due_Date__c, Remaining_Amount__c, Pause_Installment__c, Opportunity__c, Remainder_Date__c, ' +
    'Opportunity__r.Primary_Email__c, Opportunity__r.Unit__c, Opportunity__r.Unit__r.Name, Opportunity__r.CRM_Admin__c ' +
    'FROM Installment__c ' +
    'WHERE Remaining_Amount__c != 0 ' +
    'AND Due_Date__c != null ' +
    'AND Opportunity__c != null ' +
    'AND Opportunity__r.Unit__c != null ' +
    'AND Opportunity__r.Deal_Status_UI__c != \'Lost\' ' +
    'AND Name LIKE \'%Installment%\' ' +
    'ORDER BY Due_Date__c ASC'
);
    }
    
    public void execute(Database.BatchableContext bc, List<Installment__c> installments) {
        system.debug('inside the execute method');
        Boolean sendEmail = false;
        OrgWideEmailAddress owea = [
            SELECT Id, DisplayName
            FROM OrgWideEmailAddress
            WHERE DisplayName = 'Sales Agent Info'
            LIMIT 1
        ];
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
                    Integer daysDiff =  Date.today().daysBetween(inst.Due_Date__c);
                    system.debug('daysDiff'+daysDiff);
                    
                    Set<String> pausedDays = new Set<String>();
                    if(String.isNotBlank(inst.Pause_Installment__c)){
                        for(String value :inst.Pause_Installment__c.split(';')) {
                            pausedDays.add( value.trim().toLowerCase());
                            
                            system.debug('pausedDays'+pausedDays);
                        }
                    }
                    // 7 days before reminder email
                    if((daysDiff == 7 && !pausedDays.contains('0 days')) ||
                       (daysDiff == 37 && !pausedDays.contains('30 days')) ||
                       (daysDiff == 67 && !pausedDays.contains('60 days')) || 
                       (daysDiff == 97 && !pausedDays.contains('90 Days'))) {
                           
                           system.debug('inside the iff==> crm admin'+ inst.Opportunity__r.CRM_Admin__c);
                           system.debug('inside the iff==> crm admin -------> sendEmail'+ inst.Opportunity__r.CRM_Admin__c + sendEmail);
                           system.debug('inside the iff==> crm admin pausedDays'+ inst.Opportunity__r.CRM_Admin__c +pausedDays);
                           if(inst.Opportunity__r.CRM_Admin__c != null) {
                               sendCustomNotification(inst.Opportunity__r.CRM_Admin__c,inst,daysDiff);
                           }
                       }
                    else if ((daysDiff == 0 && !pausedDays.contains('0 days')) || 
                        (daysDiff == 30 && !pausedDays.contains('30 days'))|| 
                        (daysDiff == 60 && !pausedDays.contains('60 days'))|| 
                        (daysDiff == 90 && !pausedDays.contains('90 days'))) 
                    {
                        system.debug('inside the else==> crm admin pausedDays else'+ inst.Opportunity__r.CRM_Admin__c +pausedDays);
                        system.debug('inside the else==> crm admin -------> else sendEmail'+ inst.Opportunity__r.CRM_Admin__c + sendEmail);
                        sendEmail = true;
                        system.debug('sendEmail'+sendEmail);
                    }
                    if(sendEmail) {
                         
                        String htmlBody = prepareEmailBody(paymentReminder.HtmlValue, inst);
                        
                        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                        mail.setToAddresses(new String[] { inst.Opportunity__r.Primary_Email__c });
                        //mail.setCcAddresses(new String[] { 'marwa.habil@revirealty.com' });
                        mail.setSubject(paymentReminder.Subject + ' : ' + inst.Remaining_Amount__c.format());
                        mail.setHtmlBody(htmlBody);
                        mail.setWhatId(inst.Opportunity__c);
                        mail.setOrgWideEmailAddressId(owea.Id);
                        mail.setSaveAsActivity(true);
                        
                        emails.add(mail);
                        sendEmail = false;
                    }
                }
        }
        
        if (!emails.isEmpty()) {
            Messaging.sendEmail(emails);
        }
    }
    
    private static void sendCustomNotification(Id userId,Installment__c inst,Integer daysDiff) {
        
        try {
            system.debug('inside the custom notification'+userId);
            CustomNotificationType notificationType = [SELECT Id FROM CustomNotificationType WHERE DeveloperName ='BellNotification' LIMIT 1];
            system.debug('notificationType'+notificationType);
            Messaging.CustomNotification notification = new Messaging.CustomNotification();
            notification.setTitle('Upcoming Payment Reminder');
            notification.setBody('Payment reminder for installment ' + inst.Name +' will be sent in 7 days.');
            notification.setNotificationTypeId( notificationType.Id);
            notification.setTargetId(inst.Id);
            Set<String> recipientIds = new Set<String>();
            recipientIds.add(userId);
            notification.send(recipientIds);
            
        } catch(Exception e) {
            System.debug( 'Notification Error => ' + e.getMessage() );
        }
    }
    
    private static String prepareEmailBody(String htmlBody, Installment__c inst) {
        
        htmlBody = htmlBody.replace('{{{Installment__c.Remaining_Amount__c}}}', inst.Remaining_Amount__c.format());
        
        htmlBody = htmlBody.replace(
            '{{{Installment__c.Opportunity__c}}}',
            String.valueOf(inst.Opportunity__r.Unit__r.Name)
        );
        htmlBody = htmlBody.replace(
            '{{{Installment__c.Name}}}',
            String.valueOf(inst.Name)
        );
        htmlBody = htmlBody.replace(
            '{{{Installment__c.Remainder_Date__c}}}',
            String.valueOf(inst.Remainder_Date__c)
        );
        
        return htmlBody;
    }
    
    public void finish(Database.BatchableContext bc) {
    }
}