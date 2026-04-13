public class EventTriggerHelper {
    
    public static void sendEmailtoCustomer(List<Event> events){
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        List<EmailMessage> emailMsgs = new List<EmailMessage>();
        
        Set<Id> leadIds = new Set<Id>();
        for (Event ev : events) {
            if (ev.Subject != null &&
                ev.Subject.toLowerCase().contains('meeting') &&  
                ev.WhoId != null &&
                String.valueOf(ev.WhoId).startsWith('00Q')) {
                    leadIds.add(ev.WhoId);
                }
        }
        List<Lead> leads = new List<Lead>();
        if (!leadIds.isEmpty()) {
            Map<Id, Lead> leadMap = new Map<Id, Lead>(
                [SELECT Id, Email FROM Lead WHERE Id IN :leadIds AND Email!= null]
            );
            
            for (Event ev : events) {
                if (ev.Subject != null && ev.Subject.toLowerCase().contains('meeting') &&
                    ev.WhoId != null && leadMap.containsKey(ev.WhoId)) {
                        Lead ld = leadMap.get(ev.WhoId);
                        ld.Follow_up_Status__c = 'Appointment Booked';
                        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                        mail.setTargetObjectId(ld.Id);   
                        mail.setSaveAsActivity(true);  
                        mail.setToAddresses(new String[] { ld.Email});
                        mail.setSubject('Meeting Schedule – MAS Barsha Residency');
                        mail.setPlainTextBody(
                            'Thank you for your interest in Mas Barsha Residency.\n\n' +
                            'We have scheduled a meeting to present the best available units at MAS Barsha Residency and better understand what suits you ' +
                            'best, and arrange site visits if required.\n\n' +
                            'Please check your calendar for the exact date, time, and location of the meeting.\n\n' +
                            'We look forward to assisting you.\n\n' +
                            'Best regards,\n' +
                            'Your Revi Team'
                        );
                        emails.add(mail);
                        leads.add(ld);
                        
                    }
            }
        }
        if (!leads.isEmpty()) {
            update leads;
        }
        
        if (!emails.isEmpty()) {
            Messaging.sendEmail(emails);
        }
        if (!emailMsgs.isEmpty()) {
            insert emailMsgs;
        }
        
    }
    
}