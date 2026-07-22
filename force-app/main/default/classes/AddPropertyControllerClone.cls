public class AddPropertyControllerClone {

    @AuraEnabled(cacheable=true)
    public static List<Payment_Plan__c> getPaymentPlans(String unitId, String paymentType) {
        return [SELECT Id, Name, Payment_Type__c FROM Payment_Plan__c WHERE Payment_Type__c = :paymentType];
    }

    @AuraEnabled(cacheable=true)
    public static List<Product2> getSelectedUnit(String oppId) {
        Opportunity opp = [SELECT Id, Name, Unit__c, Payment_Type__c, Payment_Plans__c
                           FROM Opportunity WHERE Id = :oppId];
        return [SELECT Id, Name, View__c, Direction__c, Unit_Type__c,
                       Total_Area_SQ_FT__c, Total_Area_SQ_M__c,
                       Unit_Status__c, Floor__c, No_of_Bedroom__c, No_of_Balcony__c,
                       Option_1__c, Option_2__c, Selling_Price__c
                FROM Product2 WHERE Id = :opp.Unit__c];
    }

    @AuraEnabled
    public static String getSalesOfferPDFUrl(String paymentPlan, String unitId) {
        try {
            String paymentPlanId = [SELECT Id FROM Payment_Plan__c
                                    WHERE Name = :paymentPlan LIMIT 1].Id;
            return System.Url.getOrgDomainUrl().toExternalForm()
                + '/apex/Sales_Offer?Id=' + paymentPlanId + '&unit=' + unitId;
        } catch (Exception e) {
            System.debug('getSalesOfferPDFUrl error => ' + e.getMessage());
            return null;
        }
    }

    @AuraEnabled
    public static String assignUnitToOpportunity(String opportunityId, String unitId, String unitStatus) {
        Opportunity opp = [SELECT Id, Unit__c, Unit_Number__c FROM Opportunity
                           WHERE Id = :opportunityId LIMIT 1];
        if (opp.Unit__c != null) {
            throw new AuraHandledException('Unit is already defined for this Opportunity.');
        }
        opp.Unit__c = unitId;
       if (unitStatus == 'Frozen') {
            opp.isFrozenUnitStatus__c = true;
            opp.Frozen_Unit_Approval_Status__c = 'Pending';
       }else{
            opp.isFrozenUnitStatus__c = false;
       }
        update opp;
        return 'SUCCESS';
    }
    @AuraEnabled
    public static void sendEmailToCustomer(String paymentPlan, String opportunityId,
                                           String unitId, String contentVersionId) {
        Opportunity opp = [SELECT Id, Primary_Email__c FROM Opportunity WHERE Id = :opportunityId];

        ContentVersion cv;
        Id contentDocumentId;

        if (String.isNotBlank(contentVersionId)) {
            // ── Mobile path: reuse the preview file ──────────────────────────
            cv = [SELECT Id, VersionData, ContentDocumentId FROM ContentVersion
                  WHERE Id = :contentVersionId LIMIT 1];
            contentDocumentId = cv.ContentDocumentId;

        } else {
            // ── Desktop path: generate PDF from scratch ───────────────────────
            String paymentPlanId = [SELECT Id FROM Payment_Plan__c
                                    WHERE Name = :paymentPlan LIMIT 1].Id;
            PageReference pdfPage = Page.Sales_Offer;
            pdfPage.getParameters().put('id', paymentPlanId);
            pdfPage.getParameters().put('unit', unitId);

            Blob pdfBlob = Test.isRunningTest()
                ? Blob.valueOf('Mock PDF Content')
                : pdfPage.getContent();

            ContentVersion newCv = new ContentVersion();
            newCv.Title         = 'SalesOffer_' + DateTime.now().format('yyyyMMdd_HHmmss');
            newCv.PathOnClient  = 'SalesOffer.pdf';
            newCv.VersionData   = pdfBlob;
            insert newCv;

            cv = [SELECT Id, VersionData, ContentDocumentId FROM ContentVersion
                  WHERE Id = :newCv.Id LIMIT 1];
            contentDocumentId = cv.ContentDocumentId;

            // Link to opportunity
            ContentDocumentLink linkToOpp = new ContentDocumentLink();
            linkToOpp.ContentDocumentId = contentDocumentId;
            linkToOpp.LinkedEntityId    = opportunityId;
            linkToOpp.ShareType         = 'V';
            insert linkToOpp;
        }

        // Build download URL
        String fileUrl = URL.getOrgDomainUrl().toExternalForm()
            + '/sfc/servlet.shepherd/document/download/' + contentDocumentId;

        // Email
        Messaging.EmailFileAttachment attachment = new Messaging.EmailFileAttachment();
        attachment.setFileName('SalesOffer.pdf');
        attachment.setBody(cv.VersionData);
        attachment.setContentType('application/pdf');

        Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
        email.setToAddresses(new String[]{ opp.Primary_Email__c });
        email.setSubject('Sales Offer');
        email.setHtmlBody(
            'Dear Customer<br/><br/>Greetings from Revi Realty.<br/><br/>'
            + 'Please find below the link to download your Sales Offer:<br/>'
            + '<a href="' + fileUrl + '">Download Sales Offer</a>'
            + ' Our sales agent will be happy to assist you with any questions or further support you may require.'
            + '<br/><br/>Kind regards<br/>Revi Realty Team'
        );
        email.setSaveAsActivity(true);
        email.setWhatId(opportunityId);
        Messaging.sendEmail(new Messaging.SingleEmailMessage[]{ email });

        // Attach PDF to the EmailMessage activity record
        EmailMessage msgRec = [SELECT Id FROM EmailMessage ORDER BY CreatedDate DESC LIMIT 1];
        ContentDocumentLink linkToTask = new ContentDocumentLink();
        linkToTask.ContentDocumentId = contentDocumentId;
        linkToTask.LinkedEntityId    = msgRec.Id;
        linkToTask.ShareType         = 'V';
        insert linkToTask;
    }

    @AuraEnabled
    public static void createPaymentPlanApproval(String approvalList) {
        List<ApprovalWrapper> approvalData =
            (List<ApprovalWrapper>) JSON.deserialize(approvalList, List<ApprovalWrapper>.class);

        Map<String, Id> paymentPlanMap = new Map<String, Id>();
        for (Payment_Plan__c pp : [SELECT Id, Name FROM Payment_Plan__c]) {
            paymentPlanMap.put(pp.Name, pp.Id);
        }

        List<Payment_Plan_Approval__c> recordsToInsert = new List<Payment_Plan_Approval__c>();
        for (ApprovalWrapper item : approvalData) {
            system.debug('item.paymentPlan'+item.paymentPlan);
            if (item.paymentPlan != null && (item.paymentPlan == 'Investor Payment Plan' || item.paymentPlan == 'Investor Payment Plan 2' )) {
                system.debug('under the if condition');
                Payment_Plan_Approval__c rec = new Payment_Plan_Approval__c();
                rec.Unit__c         = item.unitId;
                rec.Opportunity__c  = item.opportunityId;
                rec.Payment_Plan__c = paymentPlanMap.get(item.paymentPlan);
                rec.Comment__c      = 'Payment plan approval request has been submitted by '
                    + UserInfo.getName() + ' for Unit ' + item.unitNumber
                    + ' with ' + item.paymentPlan + '.';
                recordsToInsert.add(rec);
            }
        }
        if (!recordsToInsert.isEmpty()) {
            insert recordsToInsert;
        }
    }

    public class ApprovalWrapper {
        @AuraEnabled public Id     unitId;
        @AuraEnabled public Id     opportunityId;
        @AuraEnabled public String paymentPlan;
        @AuraEnabled public String unitNumber;
    }

    @AuraEnabled(cacheable=true)
    public static List<Payment_Plan_Approval__c> getApprovalRecords(Id oppId) {
        return [SELECT Id, Unit__r.Name, Payment_Plan__r.Name, Approval_Status__c
                FROM Payment_Plan_Approval__c
                WHERE Opportunity__c = :oppId];
    }

    @AuraEnabled
    public static void sendDocumentToCustomer(Id recordId, Id contentVersionId) {
        Opportunity opp = [SELECT Id, Name, Primary_Email__c FROM Opportunity
                           WHERE Id = :recordId LIMIT 1];
        if (String.isBlank(opp.Primary_Email__c)) {
            throw new AuraHandledException('Primary Email is blank.');
        }
        OrgWideEmailAddress owea = [SELECT Id, DisplayName FROM OrgWideEmailAddress
                                    WHERE DisplayName = 'Sales Agent Info' LIMIT 1];
        ContentVersion cv = [SELECT Id, Title, VersionData, FileExtension
                             FROM ContentVersion WHERE Id = :contentVersionId LIMIT 1];

        Messaging.EmailFileAttachment attachment = new Messaging.EmailFileAttachment();
        attachment.setFileName(cv.Title + '.' + cv.FileExtension);
        attachment.setBody(cv.VersionData);

        Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
        email.setToAddresses(new String[]{ opp.Primary_Email__c });
        email.setOrgWideEmailAddressId(owea.Id);
        email.setSubject('Customer Document');
        email.setPlainTextBody(
            'Hi,\nGood Day!\n\n'
            + 'Please find the attached booking form document for your reference.\n'
            + 'Kindly review the document and let us know if you need any further assistance.\n\n'
            + 'Best Regards,\nSales Team'
        );
        email.setFileAttachments(new Messaging.EmailFileAttachment[]{ attachment });
        email.setSaveAsActivity(false);

        Messaging.SendEmailResult[] results = Messaging.sendEmail(
            new Messaging.SingleEmailMessage[]{ email }
        );
        if (!results[0].isSuccess()) {
            for (Messaging.SendEmailError err : results[0].getErrors()) {
                System.debug('Email Error: ' + err.getMessage());
            }
        }
    }
   @AuraEnabled
public static Map<String, String> createContentDistributionForPreview(
    String paymentPlan, String unitId, String opportunityId
) {
    try {
        // 1. Resolve payment plan Id
        String paymentPlanId = [SELECT Id FROM Payment_Plan__c
                                WHERE Name = :paymentPlan LIMIT 1].Id;

        // 2. Render VF page as PDF
        PageReference pdfPage = Page.Sales_Offer;
        pdfPage.getParameters().put('Id', paymentPlanId);
        pdfPage.getParameters().put('unit', unitId);

        Blob pdfBlob = Test.isRunningTest()
            ? Blob.valueOf('Mock PDF Content')
            : pdfPage.getContent();

        // 3. Insert ContentVersion
        ContentVersion cv = new ContentVersion();
        cv.Title          = 'SalesOffer_Preview_' + DateTime.now().format('yyyyMMdd_HHmmss');
        cv.PathOnClient   = 'SalesOffer_Preview.pdf';
        cv.VersionData    = pdfBlob;
        cv.IsMajorVersion = true;
        insert cv;

        // Re-query to get ContentDocumentId
        cv = [SELECT Id, ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id LIMIT 1];

        // 4. Link to opportunity (ShareType V = Viewer)
        ContentDocumentLink cdl = new ContentDocumentLink();
        cdl.ContentDocumentId = cv.ContentDocumentId;
        cdl.LinkedEntityId    = opportunityId;
        cdl.ShareType         = 'V';
        cdl.Visibility        = 'AllUsers';
        insert cdl;

        // 5. Create ContentDistribution for public access
        ContentDistribution dist = new ContentDistribution();
        dist.Name                             = 'SalesOffer_Preview_' + System.now().getTime();
        dist.ContentVersionId                 = cv.Id;
        dist.PreferencesAllowViewInBrowser    = true;
        dist.PreferencesLinkLatestVersion     = true;
        dist.PreferencesNotifyOnVisit         = false;
        dist.PreferencesPasswordRequired      = false;
        dist.PreferencesAllowOriginalDownload = true;
        insert dist;

        // 6. Single re-query — URL is almost always populated immediately after insert.
        //    No busy-wait loop (that consumed all CPU time and caused the fallback to fire).
        dist = [SELECT Id, DistributionPublicUrl, ContentDownloadUrl
                FROM ContentDistribution WHERE Id = :dist.Id LIMIT 1];

        String downloadUrl = dist.ContentDownloadUrl;
        String publicUrl   = dist.DistributionPublicUrl;

        System.debug('publicUrl ===> ' + publicUrl);
        System.debug('downloadUrl ===> ' + downloadUrl);

        // 7. If still blank (rare), throw a clear error instead of returning an
        //    authenticated servlet URL that will fail on mobile.
        if (String.isBlank(downloadUrl)) {
            throw new AuraHandledException(
                'The public preview URL was not generated. ' +
                'Please ensure Content Delivery is enabled in your org settings and try again.'
            );
        }

        Map<String, String> result = new Map<String, String>();
        result.put('publicUrl',         publicUrl);      // viewer page (for reference)
        result.put('publicDownloadUrl', downloadUrl);    // used by window.open on mobile
        result.put('contentVersionId',  cv.Id);
        result.put('contentDocumentId', cv.ContentDocumentId);
        return result;

    } catch (AuraHandledException ahe) {
        // Re-throw AuraHandledExceptions as-is so the message reaches the LWC toast
        throw ahe;
    } catch (Exception e) {
        System.debug('createContentDistributionForPreview error => ' + e.getMessage());
        throw new AuraHandledException('Unable to generate preview: ' + e.getMessage());
    }
}

    @AuraEnabled
    public static void deletePreviousPreviewFile(String contentDocumentId) {
        if (String.isBlank(contentDocumentId)) return;
        try {
            List<ContentDocument> docs = [SELECT Id FROM ContentDocument
                                          WHERE Id = :contentDocumentId LIMIT 1];
            if (!docs.isEmpty()) {
                delete docs;
            }
        } catch (Exception e) {
            System.debug('deletePreviousPreviewFile error => ' + e.getMessage());
        }
    }
     @AuraEnabled(cacheable=true)
    public static Boolean checkIsFrozenUnuit(Id opportunityId) {
        
        Opportunity opp = [SELECT Id,Approval_Status__c,Unit__c, Unit__r.Unit_Status__c,isFrozen__c
            FROM Opportunity WHERE Id = :opportunityId LIMIT 1];
        
        if( opp.Unit__c != null && opp.isFrozen__c == true){
            return true;
        }
        
        return false;
    }
}