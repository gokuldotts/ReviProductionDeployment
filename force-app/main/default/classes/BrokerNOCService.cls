public with sharing class BrokerNOCService {

    @AuraEnabled
    public static void sendBrokerNOC(Id brokerId){

        Broker__c broker = [
            SELECT Id, Name, Project_Name__c, Email__c, Status__c
            FROM Broker__c
            WHERE Id = :brokerId
            LIMIT 1
        ];

        if(String.isBlank(broker.Email__c)){
            throw new AuraHandledException('Broker email not found.');
        }


        // Generate PDF
        PageReference pdfPage = Page.BrokerNOC;
        pdfPage.getParameters().put('id', broker.Id);
        Blob pdfBlob;
        if (Test.isRunningTest()) {
            pdfBlob = Blob.valueOf('Dummy PDF');
        } else {
            pdfBlob = pdfPage.getContentAsPDF();
        }
        // Attachment
        Messaging.EmailFileAttachment attachment = new Messaging.EmailFileAttachment();
        attachment.setFileName('Broker_NOC.pdf');
        attachment.setBody(pdfBlob);
        attachment.setContentType('application/pdf');

        // Email
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new String[] { broker.Email__c });
        mail.setSubject('Broker NOC - ' + broker.Project_Name__c);
        mail.setPlainTextBody(
            'Dear ' + broker.Name + ',\n\n' +
            'Please find attached the Broker NOC document.\n\n' +
            'Regards,\nMAS Real Estate Development'
        );
        mail.setFileAttachments(new Messaging.EmailFileAttachment[] { attachment });
        mail.setWhatId(broker.Id);
        

        Messaging.SendEmailResult[] results =
            Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });

        if(!results[0].isSuccess()){
            throw new AuraHandledException(results[0].getErrors()[0].getMessage());
        }
        broker.Status__c = 'NOC Sent';
        Database.update(broker, false);
    }
}