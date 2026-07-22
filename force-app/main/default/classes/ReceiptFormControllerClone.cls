public class ReceiptFormControllerClone {
    @AuraEnabled
    public static Map<String, String> getReceiptPDFUrl(String receiptId, Boolean isMobile) {
        Map<String, String> result = new Map<String, String>();
        
        if (String.isBlank(receiptId)) {
            return result;
        }
        
        Receipt__c receipt = [
            SELECT Id, Receipt_ContentDocumentId__c
            FROM Receipt__c
            WHERE Id = :receiptId
            LIMIT 1
        ];
        
        PageReference pdfPage = Page.Receipt;
        pdfPage.getParameters().put('id', receiptId);
        
        Blob pdfBlob;
        if (Test.isRunningTest()) {
            pdfBlob = Blob.valueOf('Mock PDF Content');
        } else {
            pdfBlob = pdfPage.getContent();
        }
        
        ContentVersion contentVersion = new ContentVersion();
        contentVersion.Title = 'Receipt_' + DateTime.now().format('yyyyMMdd_HHmmss');
        contentVersion.PathOnClient = 'Receipt.pdf';
        contentVersion.VersionData = pdfBlob;
        insert contentVersion;
        
        ContentVersion insertedVersion = [
            SELECT Id, ContentDocumentId
            FROM ContentVersion
            WHERE Id = :contentVersion.Id
            LIMIT 1
        ];
        
        receipt.Receipt_ContentDocumentId__c = insertedVersion.ContentDocumentId;
        update receipt;
        
        ContentDocumentLink linkToReceipt = new ContentDocumentLink();
        linkToReceipt.ContentDocumentId = insertedVersion.ContentDocumentId;
        linkToReceipt.LinkedEntityId = receiptId;
        linkToReceipt.ShareType = 'V';
        insert linkToReceipt;
        
        String orgUrl = System.Url.getOrgDomainUrl().toExternalForm();
        
        result.put('iframeUrl', orgUrl + '/apex/Receipt?id=' + receiptId);
        result.put('downloadUrl', orgUrl + '/sfc/servlet.shepherd/version/download/' + insertedVersion.Id + '?operationContext=S1');
        
        if (isMobile == true) {
            ContentDistribution cd = new ContentDistribution();
            cd.Name = 'Receipt Public Link';
            cd.ContentVersionId = insertedVersion.Id;
            cd.PreferencesAllowViewInBrowser = true;
            cd.PreferencesAllowOriginalDownload = true;
            cd.PreferencesNotifyOnVisit = false;
            insert cd;
            
            cd = [
                SELECT Id, DistributionPublicUrl, ContentDownloadUrl
                FROM ContentDistribution
                WHERE Id = :cd.Id
                LIMIT 1
            ];
            
            result.put('publicUrl', cd.DistributionPublicUrl);
            result.put('publicDownloadUrl', cd.ContentDownloadUrl);
        }
        
        return result;
    }
    
    
    @AuraEnabled
    public static void sendReceiptToCustomer(Id receiptId, String opportunityId) {
        
        PageReference pdfPage = Page.Receipt;
        pdfPage.getParameters().put('id', receiptId);
        //Blob pdfBlob = pdfPage.getContent();
        Blob pdfBlob;
        if (Test.isRunningTest()) {
            // Use mock blob in test context
            pdfBlob = Blob.valueOf('Mock PDF Content');
        } else {
            pdfBlob = pdfPage.getContent();
        }
        
        Opportunity opp = [Select Id,Primary_Email__c From Opportunity Where Id=:opportunityId];
        Receipt__c receipt = [SELECT Id,Receipt_ContentDocumentId__c FROM Receipt__c Where Id=:receiptId LIMIT 1];
        
        Messaging.EmailFileAttachment attachment = new Messaging.EmailFileAttachment();
        attachment.setFileName('Receipt.pdf');
        attachment.setBody(pdfBlob);
        attachment.setContentType('application/pdf');
        
        Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
        email.setToAddresses(new String[] { opp.Primary_Email__c });
        email.setSubject('Your Payment Receipt');
        email.setPlainTextBody('Please find your Payment Receipt.');
        email.setFileAttachments(new Messaging.EmailFileAttachment[] { attachment });
        email.setSaveAsActivity(true);
        email.setWhatId(opportunityId);
        Messaging.sendEmail(new Messaging.SingleEmailMessage[] { email });
        
        EmailMessage msgRec = [SELECT Id FROM EmailMessage ORDER BY CreatedDate DESC LIMIT 1];
        ContentDocumentLink linkToTask = new ContentDocumentLink();
        linkToTask.ContentDocumentId = receipt.Receipt_ContentDocumentId__c;
        linkToTask.LinkedEntityId = msgRec.Id;
        linkToTask.ShareType = 'V';
        insert linkToTask;
    }
    
    @AuraEnabled
    public static Receipt__c createPaymentReceipt(Map<String,Object> fields, List<Id> chargeIds){
        string oppName;
        Receipt__c receipt = new Receipt__c();
        if (fields.containsKey('Amount__c')) {
            receipt.Amount__c = Decimal.valueOf(String.valueOf(fields.get('Amount__c')));
        }
        if (fields.containsKey('Payment_Date__c')) {
            receipt.Payment_Date__c = Date.valueOf((String)fields.get('Payment_Date__c'));
        }
        if (fields.containsKey('Payment_Type__c')) {
            receipt.Payment_Type__c = (String)fields.get('Payment_Type__c');
        }
        if (fields.containsKey('Type__c')) {
            receipt.Type__c = (String)fields.get('Type__c');
        }
        if (fields.containsKey('Receipt_Type__c')) {
            receipt.Receipt_Type__c = (String)fields.get('Receipt_Type__c');
        }
        if (fields.containsKey('Cheque_Number__c')) {
            receipt.Cheque_Number__c = (String)fields.get('Cheque_Number__c');
        }
        if (fields.containsKey('Bank_Reference_Number__c')) {
            receipt.Bank_Reference_Number__c = (String)fields.get('Bank_Reference_Number__c');
        }
        
        if (fields.containsKey('Opportunity__c')) {
            receipt.Opportunity__c = (Id)fields.get('Opportunity__c');
        }
        
        insert receipt;
        
        
        if(receipt.Type__c == 'Charges'){
            List<Receipt_Line_Item__c> lineItemsToInsert = new List<Receipt_Line_Item__c>();
            List<Opportunity_Charge__c> charges =  [SELECT Id, Name, Amount__c,Is_Charges_Paid__c FROM Opportunity_Charge__c WHERE Id IN :chargeIds];
            
            for(Opportunity_Charge__c ch : charges){
                ch.Is_Charges_Paid__c = true;
                lineItemsToInsert.add(new Receipt_Line_Item__c(
                    Receipt__c = receipt.Id,
                    Opportunity_Charge__c = ch.Id,
                    Paid_Amount__c = ch.Amount__c,
                    Paid_Date__c = Date.Today()
                ));
                
            }
            
            update charges;
            insert lineItemsToInsert;
            
            List<Contract> contractsToInsert = new List<Contract>();
            List<Opportunity_Charge__c> allCharges = [SELECT Id, Name, Amount__c, Is_Charges_Paid__c FROM Opportunity_Charge__c
                                                      WHERE Opportunity__c = :receipt.Opportunity__c AND Is_Charges_Paid__c = true];
            
            Boolean hasInitialOqoodFees = false;
            Boolean hasAdminFee = false;
            
            for (Opportunity_Charge__c ch : allCharges) {
                if (ch.Name == 'Initial Oqood fees') {
                    hasInitialOqoodFees = true;
                }
                
            }
            List<Contract> existingContracts = [
                SELECT Id 
                FROM Contract 
                WHERE Opportunity__c = :receipt.Opportunity__c
                LIMIT 1
            ];
            
            if (hasInitialOqoodFees && existingContracts.isEmpty()){
                system.debug('receipt.Opportunity__c-->'+receipt.Opportunity__c);
                
                Opportunity relatedOpp = [SELECT Id,Name, AccountId,Unit__c,Unit__r.Building__c,Unit__r.Project__c
                                          FROM Opportunity WHERE Id = :receipt.Opportunity__c LIMIT 1];
                system.debug('relatedOpp-->'+relatedOpp);
                oppName = relatedOpp.Name;
                Contract contract = new Contract();
                contract.Opportunity__c = relatedOpp.Id;
                contract.StartDate = Date.today();
                contract.ContractTerm = 2;
                contract.Unit__c = relatedOpp.Unit__c;
                contract.AccountId = relatedOpp.AccountId;
                contract.Building__c = relatedOpp.Unit__r.Building__c;
                contract.Project__c = relatedOpp.Unit__r.Project__c; 
                
                contractsToInsert.add(contract);
                System.debug('contract--->' + contract);
                if (!contractsToInsert.isEmpty()) {
                    insert contractsToInsert;
                }
            }
            
            
        }
        
        if(receipt.Receipt_Type__c == 'Payment' && receipt.Type__c != 'Charges'){
            calculatePayment(receipt);
        }
        Opportunity opp = [SELECT Id, Name, CRM_Admin__c,Sales_Agent__c FROM Opportunity WHERE Id = :receipt.Opportunity__c LIMIT 1];
        system.debug('opp'+opp);
        CustomNotificationType notificationType = [SELECT Id, DeveloperName FROM CustomNotificationType WHERE DeveloperName='BellNotification'];
        Set<String> salesAgentIds = new Set<String>();
        for(User u : [
            SELECT Id,name 
            FROM User 
            WHERE (Name ='Marwa Habil' or (id =: opp.CRM_Admin__c or id=:opp.Sales_Agent__c))
            AND IsActive = true
        ]){
            Messaging.CustomNotification notification = new Messaging.CustomNotification();
            notification.setTitle('New Receipt is created');
            notification.setBody('"New Receipt has been created for '+ opp.Name);
            notification.setNotificationTypeId(notificationType.Id);
            notification.setTargetId(receipt.Id);
            Set<String> addressee = new Set<String>();
            addressee.add(u.id);
            notification.send(addressee);
        }
        return receipt;
        
    }
    
    public static void calculatePayment(Receipt__c receipt){
        Opportunity relatedOpp = [SELECT Id, Booking_Amount__c,Unit__c,Is_Booking_Amount_Paid__c FROM Opportunity WHERE Id=:receipt.Opportunity__c];
        Product2 unit = [SELECT Name, Unit_Type__c,Project__r.Name,Project__c FROM Product2 WHERE Id = :relatedOpp.Unit__c];
        if (relatedOpp != null){
            if(receipt.Type__c == 'Booking'){
                relatedOpp.Booking_date__c = Date.Today();
                relatedOpp.Is_Booking_Amount_Paid__c = true;
                relatedOpp.StageName = 'Booking';
                update relatedOpp;
                if(unit!=null){
                    unit.Unit_Status__c = 'Reserved';
                    update unit;
                }
            }
            if(receipt.Type__c == 'Reservation'){
                relatedOpp.Reservation_Date__c = Date.Today();
                relatedOpp.Is_Reservation_Amount_Paid__c = true;
                relatedOpp.StageName = 'Reserved';
                update relatedOpp;
                
            }
        }
        
        
        // Fetch installments in ascending order
        Map<Id, List<Installment__c>> oppIdToInstallments = new Map<Id, List<Installment__c>>();
        
        for (Installment__c inst : [SELECT Id, Opportunity__c, Grand_Total__c, Amount_Paid__c, Remaining_Amount__c,
                                    Full_Amount_Paid__c, Sequence_Number__c FROM Installment__c WHERE Opportunity__c =:receipt.Opportunity__c
                                    ORDER BY Sequence_Number__c ASC]) {
                                        if (!oppIdToInstallments.containsKey(inst.Opportunity__c)) {
                                            oppIdToInstallments.put(inst.Opportunity__c, new List<Installment__c>());
                                        }
                                        oppIdToInstallments.get(inst.Opportunity__c).add(inst);
                                    }
        
        List<Installment__c> installmentsToUpdate = new List<Installment__c>();
        List<Receipt_Line_Item__c> lineItemsToInsert = new List<Receipt_Line_Item__c>();
        
        Decimal remainingAmount = receipt.Amount__c;
        List<Installment__c> installments = oppIdToInstallments.get(receipt.Opportunity__c);
        
        // Apply forward payments
        for (Installment__c inst : installments) {
            if (remainingAmount <= 0) break;
            
            Decimal total = inst.Grand_Total__c != null ? inst.Grand_Total__c : 0;
            Decimal paid = inst.Amount_Paid__c != null ? inst.Amount_Paid__c : 0;
            Decimal due = total - paid;
            
            if (due <= 0) continue;
            
            Decimal applyAmount = Math.min(due, remainingAmount);
            inst.Amount_Paid__c = (paid + applyAmount).setScale(2);
            inst.Full_Amount_Paid__c = (inst.Amount_Paid__c >= total); 
            
            if(applyAmount > 0){
                lineItemsToInsert.add(new Receipt_Line_Item__c(
                    Receipt__c = receipt.Id,
                    Installment__c = inst.Id,
                    Paid_Amount__c = applyAmount,
                    Paid_Date__c = Date.Today()
                ));
            }
            remainingAmount -= applyAmount;
            installmentsToUpdate.add(inst);
        }
        
        if (!installmentsToUpdate.isEmpty()) {
            update installmentsToUpdate;
        }
        if (!lineItemsToInsert.isEmpty()) {
            insert lineItemsToInsert;
        }
    }
    
    @AuraEnabled(cacheable=true)
    public static List<Opportunity_Charge__c> getCharges(Id opportunityId){
        return [SELECT Id, Name, Amount__c,Is_Charges_Paid__c FROM Opportunity_Charge__c WHERE Opportunity__c = :opportunityId];
    }
    @AuraEnabled(cacheable=true)
    public static List<User> getActiveUsers() {
        return [
            SELECT Id, Name, Email, Phone, Profile.Name
            FROM User
            WHERE IsActive = true
            ORDER BY Name
        ];
    }    
    
    @AuraEnabled
    public static void sendReceiptToInternalUsers(Id receiptId, Id opportunityId, List<String> userEmails) {
        system.debug('receiptId'+receiptId);
        system.debug('opportunityId'+opportunityId);
        system.debug('userEmails'+userEmails);
        OrgWideEmailAddress owea = [
            SELECT Id, DisplayName
            FROM OrgWideEmailAddress
            WHERE DisplayName = 'Sales Agent Info'
            LIMIT 1
        ];
        
        PageReference pdfPage = Page.Receipt;
        pdfPage.getParameters().put('id', receiptId);
        
        Blob pdfBlob;
        if (Test.isRunningTest()) {
            pdfBlob = Blob.valueOf('Mock PDF Content');
        } else {
            pdfBlob = pdfPage.getContent();
        }
        Opportunity opp = [
            SELECT Id, Name 
            FROM Opportunity 
            WHERE Id = :opportunityId
        ];
        
        Receipt__c receipt = [
            SELECT Id,Name, Receipt_ContentDocumentId__c 
            FROM Receipt__c 
            WHERE Id = :receiptId 
            LIMIT 1
        ];
        
        Messaging.EmailFileAttachment attachment = new Messaging.EmailFileAttachment();
        attachment.setFileName('Receipt.pdf');
        attachment.setBody(pdfBlob);
        attachment.setContentType('application/pdf');
        
        String body = 'Hello ,\n\n'
            + 'A new payment receipt has been generated for the following Opportunity:\n'
            + 'Opportunity Name: ' + opp.Name + '\n'
            + 'Receipt No. : ' + receipt.Name + '\n\n'
            + 'Please find the attached receipt for your reference.\n\n';
        
        Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
        email.setToAddresses(userEmails);  
        email.setSubject('New Receipt Generated - ' + opp.Name);
        email.setPlainTextBody(body);
        email.setOrgWideEmailAddressId(owea.Id);
        email.setFileAttachments(new Messaging.EmailFileAttachment[] { attachment });
        email.setSaveAsActivity(true);
        email.setWhatId(opportunityId);
        
        Messaging.sendEmail(new Messaging.SingleEmailMessage[] { email });
    }
    
}