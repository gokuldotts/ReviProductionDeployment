public class AddPropertyController {
    
    @AuraEnabled(cacheable=true)
    public static List<Payment_Plan__c> getPaymentPlans(String unitId,String paymentType) {
        System.debug('unitId - '+ unitId);
        System.debug('query - '+ [SELECT Id, Name FROM Payment_Plan__c]);
        return [SELECT Id, Name,Payment_Type__c FROM Payment_Plan__c WHERE Payment_Type__c=:paymentType];
    }
    @AuraEnabled(cacheable=true)
    public static List<Product2> getSelectedUnit(String oppId) {
        System.debug('unitId - '+ oppId);
        Opportunity opp = [ SELECT Id, Name, Unit__c FROM Opportunity WHERE Id = :oppId];
        return [SELECT Id, Name,View__c,Direction__c,Unit_Type__c,Total_Area_SQ_FT__c,Total_Area_SQ_M__c,
                Unit_Status__c, Floor__c, No_of_Bedroom__c,No_of_Balcony__c,Option_1__c,Option_2__c,Selling_Price__c FROM Product2 WHERE Id =:opp.Unit__c];
    }
    
    
    @AuraEnabled
public static String getSalesOfferPDFUrl(String paymentPlanId, String unitId) {
system.debug('paymentPlanId'+paymentPlanId);
system.debug('paymentPlanId'+unitId);
return System.Url.getOrgDomainUrl().toExternalForm() + '/apex/Sales_Offer?Id=' + paymentPlanId + '&unit=' + unitId;
}
    /*@AuraEnabled
    public static String getSalesOfferPDFUrl(String paymentPlanId, String unitId) {
        system.debug('paymentPlanId'+paymentPlanId);
        system.debug('paymentPlanId'+unitId);
        PageReference pdfPage = Page.Sales_Offer;
        pdfPage.getParameters().put('Id', paymentPlanId);
        pdfPage.getParameters().put('unit', unitId);
        
        // Render page as PDF
        Blob pdfBlob;
        
        try {
            pdfBlob = pdfPage.getContentAsPDF();
        } catch (Exception e) {
            throw new AuraHandledException('Error generating PDF: ' + e.getMessage());
        }
        
        // Create ContentVersion (File)
        ContentVersion cv = new ContentVersion();
        cv.Title = 'Sales Offer - ' + Date.today();
        cv.PathOnClient = 'Sales_Offer.pdf';
        cv.VersionData = pdfBlob;
        cv.IsMajorVersion = true;
        
        insert cv;
        
        // Link file to the Unit record
        ContentDocumentLink cdl = new ContentDocumentLink();
        cdl.ContentDocumentId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id].ContentDocumentId;
        
        cdl.LinkedEntityId = unitId;
        cdl.ShareType = 'V';
        cdl.Visibility = 'AllUsers';
        
        insert cdl;
        System.debug('cdl--.'+cdl);
        
        return unitId;
    }*/
    
    
    
    @AuraEnabled
    public static String assignUnitToOpportunity(String opportunityId, String unitId) {
        system.debug('opportunityId-->'+opportunityId);
        system.debug('unitId-->'+unitId);
        Opportunity opp = [SELECT Id, Unit__c FROM Opportunity WHERE Id = :opportunityId LIMIT 1];
        
        if (opp.Unit__c != null) {
            throw new AuraHandledException('Unit is already defined for this Opportunity.');
        }
        
        opp.Unit__c = unitId;
        update opp;
        return 'SUCCESS';
    }
    
    @AuraEnabled
    public static void sendEmailToCustomer(String paymentPlanId, String opportunityId,String unitId) {
        system.debug('unitId-->'+unitId);
        PageReference pdfPage = Page.Sales_Offer;
        pdfPage.getParameters().put('id', paymentPlanId);
        pdfPage.getParameters().put('unit', unitId);
        //Blob pdfBlob = pdfPage.getContent();
        Blob pdfBlob;
        if (Test.isRunningTest()) {
            // Use mock blob in test context
            pdfBlob = Blob.valueOf('Mock PDF Content');
        } else {
            //pdfBlob = pdfPage.getContent();
            pdfBlob = pdfPage.getContent();
            
        }
        
        Opportunity opp = [Select Id,Primary_Email__c From Opportunity Where Id=:opportunityId];
        
        ContentVersion contentVersion = new ContentVersion();
        contentVersion.Title = 'SalesOffer_' + DateTime.now().format('yyyyMMdd_HHmmss');
        contentVersion.PathOnClient = 'SalesOffer.pdf';
        contentVersion.VersionData = pdfBlob;
        insert contentVersion;
        
        ContentVersion insertedVersion = [SELECT Id,VersionData,ContentDocumentId FROM ContentVersion WHERE Id = :contentVersion.Id LIMIT 1];
        String fileUrl = URL.getOrgDomainUrl().toExternalForm()+ '/sfc/servlet.shepherd/document/download/' + insertedVersion.ContentDocumentId;
        
        
        ContentDocumentLink linkToOpportunity = new ContentDocumentLink();
        linkToOpportunity.ContentDocumentId = insertedVersion.ContentDocumentId;
        linkToOpportunity.LinkedEntityId = opportunityId;
        linkToOpportunity.ShareType = 'V';
        insert linkToOpportunity;
        
        
        Messaging.EmailFileAttachment attachment = new Messaging.EmailFileAttachment();
        attachment.setFileName('SalesOffer.pdf');
        //attachment.setBody(pdfBlob);
        attachment.setBody(insertedVersion.VersionData);
        attachment.setContentType('application/pdf');
        
        Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
        email.setToAddresses(new String[] { opp.Primary_Email__c });
        email.setSubject('Sales Offer');
        email.setHtmlBody('Dear Customer<br/><br/>Greetings from Revi Realty.<br/><br/>Please find below the link to download your Sales Offer:<br/>' 
                          +'<a href="' + fileUrl + '">Download Sales Offer</a>'+' Our sales agent will be happy to assist you with any questions or further support you may require.'+'<br/><br/>Kind regards<br/>Revi Realty Team');
        email.setSaveAsActivity(true);
        email.setWhatId(opportunityId);
        Messaging.sendEmail(new Messaging.SingleEmailMessage[] { email });
        
        EmailMessage msgRec = [SELECT Id FROM EmailMessage ORDER BY CreatedDate DESC LIMIT 1];
        ContentDocumentLink linkToTask = new ContentDocumentLink();
        linkToTask.ContentDocumentId = insertedVersion.ContentDocumentId;
        linkToTask.LinkedEntityId = msgRec.Id;
        linkToTask.ShareType = 'V';
        insert linkToTask;
    }  
}