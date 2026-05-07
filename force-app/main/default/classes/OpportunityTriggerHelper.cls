public class OpportunityTriggerHelper {
       public static void addSalesAgent(List<Opportunity> newOppList){
        for (Opportunity newOpp : newOppList){
            newOpp.Sales_Agent__c = newOpp.OwnerId;
        }
    }
    
    public static void updateUnitStatus(List<Opportunity> newOppList, Map<Id, Opportunity> oldMap){
        List<Product2> units = new List<Product2>(); 
        for (Opportunity newOpp : newOppList){
            Product2 unit = new Product2();
            if(oldMap.get(newOpp.Id).Unit__c != null && newOpp.Unit__c == null){
                unit.Id = oldMap.get(newOpp.Id).Unit__c;
                unit.Unit_Status__c = 'Available';
                units.add(unit);
            }
            
            if(oldMap.get(newOpp.Id).Unit__c == null && newOpp.Unit__c != null){
                unit.Id = newOpp.Unit__c;
                unit.Unit_Status__c = 'Pending Booking';
                units.add(unit);
            }
            
            if(newOpp.Unit__c != null && newOpp.StageName == 'Sold' && newOpp.StageName!= oldMap.get(newOpp.Id).StageName){
                unit.Id = newOpp.Unit__c;
                unit.Unit_Status__c = 'Sold';
                unit.Sold_Price__c = newOpp.Total_Unit_Price__c;
                units.add(unit);
                
            }
            
            if(newOpp.Unit__c != null && newOpp.StageName == 'Closed Won' && newOpp.StageName!= oldMap.get(newOpp.Id).StageName ){
                unit.Id = newOpp.Unit__c;
                unit.Unit_Status__c = 'Deal Completed';
                units.add(unit);
            }
            if(newOpp.Unit__c != null && newOpp.StageName == 'Closed Lost' && newOpp.StageName!= oldMap.get(newOpp.Id).StageName){
                unit.Id = newOpp.Unit__c;
                unit.Unit_Status__c = 'Available';
                units.add(unit);
            }
            
        }
        if(!units.isEmpty()){
            update units;
        }
        
    }
    
    public static void sendEmailandNotification(List<Opportunity> newOppList, Map<Id, Opportunity> oldMap){
        CustomNotificationType notificationType = [SELECT Id, DeveloperName FROM CustomNotificationType WHERE DeveloperName='BellNotification'];
        Set<Id> OppId = new Set<Id>();
        for (Opportunity newOpp : newOppList) {
            Id oldOwnerId = (oldMap != null && oldMap.containsKey(newOpp.Id) && oldMap.get(newOpp.Id) != null)
                ? oldMap.get(newOpp.Id).OwnerId : null;
            if(newOpp.OwnerId != oldOwnerId){
                if(newOpp.Primary_Email__c!=null){
                    OppId.add(newOpp.id);
                }
             
                Messaging.CustomNotification notification = new Messaging.CustomNotification();
                String OppName = String.isNotBlank(newOpp.Name) ? newOpp.Name : 'Opportunity';
                
                if (OppName.startsWith('null')) {
                    OppName = OppName.replace('null', '').trim();
                }
                
                notification.setTitle('New Opportunity Assigned');
                notification.setBody('Opportunity "' + OppName + '" has been assigned to you.');
                //notification.setBody('Opportunity "' + newOpp.Name + '" has been assigned to you.');
                notification.setNotificationTypeId(notificationType.Id);
                notification.setTargetId(newOpp.Id);
                Set<String> addressee = new Set<String>();
                addressee.add(newOpp.OwnerId);
                notification.send(addressee);
            }
            if(!OppId.isEmpty()){
                sendEmail(OppId);
            }
        }
    }
    public static void sendEmail(Set<Id> OppId){
        EmailTemplate mailTemplate = [SELECT Id, DeveloperName, Name, Subject, HtmlValue, Body FROM EmailTemplate
                                      WHERE Name =:'Opportunity Customer Assignment Template' LIMIT 1];
        List<Messaging.EmailFileAttachment> attachmentList = new  List<Messaging.EmailFileAttachment>();
        List<Messaging.SingleEmailMessage> mails = new List<Messaging.SingleEmailMessage>();
        if(OppId!=null){
            List<Opportunity> oppList = [SELECT Id,Name,Account_Name__c,Primary_Email__c,Owner_Email__c,Owner_Name__c,Owner_Phone__c FROM Opportunity WHERE Id IN:OppId];
            for(Opportunity opp : oppList){
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                mail.setToAddresses(new List<String>{opp.Primary_Email__c});
                mail.setCcAddresses(new List<String>{opp.Owner_Email__c});
                mail.setSubject(mailTemplate.Subject);
                mail.setHtmlBody(getDynamicBody(mailTemplate.HtmlValue, opp));
                mail.setwhatid(Opp.Id);
                mail.setSaveAsActivity(true);
                mails.add(mail);
            }
        }
        if (!mails.isEmpty()) {
             //Messaging.sendEmail(mails);
        }
        
    }
    public static String getDynamicBody(String body, Opportunity opp){
        body = body.replace('{{{Opportunity.Account_Name__c}}}', String.isNotBlank(opp.Account_Name__c)?opp.Account_Name__c : 'N/A');
        body = body.replace('{{{Opportunity.Name}}}',String.isNotBlank(opp.Name) ? opp.Name : 'N/A');
        body = body.replace('{{{Opportunity.Owner_Name__c}}}', String.isNotBlank(opp.Owner_Name__c) ? opp.Owner_Name__c : 'N/A');
        body = body.replace('{{{Opportunity.Owner_Email__c}}}',String.isNotBlank(opp.Owner_Email__c) ? opp.Owner_Email__c : 'N/A');
        body = body.replace('{{{Opportunity.Owner_Phone__c}}}',String.isNotBlank(opp.Owner_Phone__c) ? opp.Owner_Phone__c : 'N/A');
        return body;
    }
    
    public static void createDocuments(List<Opportunity> newOppList){
        List<Document_Set_Up_Config__mdt> documentList = [SELECT Id, MasterLabel FROM Document_Set_Up_Config__mdt WHERE Sobject__c ='Opportunity'];
        List<Document__c> docListForOpportunity = new List<Document__c>();
        for(Opportunity opp : newOppList){
            for(Document_Set_Up_Config__mdt doc : documentList){
                Document__c oppDoc = new Document__c();
                oppDoc.Opportunity__c = opp.Id;
                oppDoc.Document_Name__c = doc.MasterLabel;
                docListForOpportunity.add(oppDoc);
            }
        }
        if(!docListForOpportunity.isEmpty()){
            insert docListForOpportunity;
        }
        
    }
    
    public static void validateOpportunity(List<Opportunity> newOppList){
        List<Discount__c> disList = [SELECT Id,Opportunity__c,Discount_Amount__c FROM Discount__c WHERE Discount_Amount__c = null];
        Map<Id, List<Discount__c>> oppIdToDiscounts = new Map<Id, List<Discount__c>>();
        
        for (Discount__c d : disList) {
            if (!oppIdToDiscounts.containsKey(d.Opportunity__c)) {
                oppIdToDiscounts.put(d.Opportunity__c, new List<Discount__c>());
            }
            oppIdToDiscounts.get(d.Opportunity__c).add(d);
        }
        
        for (Opportunity newOpp : newOppList) {
            List<Discount__c> relatedDiscount = oppIdToDiscounts.get(newOpp.Id);
            
            if(newOpp.Payment_Plans__c != null && newOpp.Payment_Type__c == null){
                newOpp.addError('Please add the payment type.');
            }
            if(relatedDiscount!=null){
                for(Discount__c dis:relatedDiscount){
                    if(dis.Discount_Amount__c == null){
                        //newOpp.addError('You cannot add a Payment Plan because the discount is not approved yet.');
                    }
                }
            }
        }
    }
    public static void assignCRM(List<Opportunity> opps, Map<Id, Opportunity> oldMap) {
        
        // Load CRM Admins
        CRM_Admin_Config__mdt cfg = CRM_Admin_Config__mdt.getInstance('CRM_Admin');
        
        List<Id> admins = new List<Id>();
        if (cfg.Admin1__c != null) admins.add(cfg.Admin1__c);
        if (cfg.Admin2__c != null) admins.add(cfg.Admin2__c);
        if (cfg.Admin3__c != null) admins.add(cfg.Admin3__c);
        
        if (admins.isEmpty()) return;
        
        // Load last assigned user
        CRM_Admin_Assignment__c setting = [
            SELECT Id, Last_Assigned_User__c
            FROM CRM_Admin_Assignment__c
            WHERE Name = 'Last Assigned UserId'
            LIMIT 1
        ];
        
        Id lastAssigned = setting.Last_Assigned_User__c;
        
        for (Opportunity o : opps) {
            Opportunity oldOpp = oldMap.get(o.Id);
            
            if (o.StageName == 'Booking' && o.StageName != oldOpp.StageName) {
                
                Integer nextIndex = 0;
                
                if (lastAssigned != null && admins.contains(lastAssigned)) {
                    nextIndex = admins.indexOf(lastAssigned) + 1;
                    if (nextIndex >= admins.size()) {
                        nextIndex = 0; // rotate
                    }
                }
                
                Id assignTo = admins[nextIndex];
                o.OwnerId = assignTo;
                o.CRM_Admin__c = assignTo;
                lastAssigned = assignTo;
            }
        }
        
        // Save last assigned user
        setting.Last_Assigned_User__c = lastAssigned;
        upsert setting;
    }
    
    public static void adjustPaymentOfNewOpp(List<Opportunity> opps, Map<Id, Opportunity> oldMap) {
        List<Opportunity> oppListToProcess  = new List<Opportunity>();
        for (Opportunity newOpp : opps) {
            Opportunity oldOpp = oldMap.get(newOpp.Id);
            if (newOpp.Discount_Approved__c == true && newOpp.Discount_Approved__c != oldOpp.Discount_Approved__c) {
                oppListToProcess.add(newOpp);
            }
        }
        List<Receipt__c> receipts = [SELECT Id, Amount__c, CreatedDate, Opportunity__c FROM Receipt__c WHERE Opportunity__c IN :oppListToProcess 
                                     AND Type__c != 'Charges' ORDER BY CreatedDate ASC];
        
        List<Installment__c> installments = [SELECT Id,Amount_Paid__c,Grand_Total__c,Opportunity__c,Sequence_Number__c FROM Installment__c
                                             ORDER BY Sequence_Number__c ASC];
        
        Map<Id, List<Installment__c>> oppToInstallments = new Map<Id, List<Installment__c>>();
        for (Installment__c inst : installments) {
            if (!oppToInstallments.containsKey(inst.Opportunity__c)) {
                oppToInstallments.put(inst.Opportunity__c, new List<Installment__c>());
            }
            oppToInstallments.get(inst.Opportunity__c).add(inst);
        }
        
        Map<Id, Installment__c> installmentsToUpdateMap = new Map<Id, Installment__c>();
        List<Receipt_Line_Item__c> lineItemsToInsert = new List<Receipt_Line_Item__c>();
        
        if(!receipts.isEmpty()){
            for (Receipt__c rec : receipts) {
                Decimal remaining = rec.Amount__c;
                List<Installment__c> instList = oppToInstallments.get(rec.Opportunity__c);
                for (Installment__c inst : instList) {
                    if (remaining <= 0) break;
                    
                    Decimal total = inst.Grand_Total__c != null ? inst.Grand_Total__c : 0;
                    Decimal paid = inst.Amount_Paid__c != null ? inst.Amount_Paid__c : 0;
                    Decimal due = total - paid;
                    
                    if (due <= 0) continue;
                    
                    Decimal applyAmount = Math.min(due, remaining);
                    inst.Amount_Paid__c = paid + applyAmount;
                    inst.Full_Amount_Paid__c = (inst.Amount_Paid__c >= total); 
                    
                    
                    if (applyAmount > 0) {
                        lineItemsToInsert.add(new Receipt_Line_Item__c(
                            Receipt__c = rec.Id,
                            Installment__c = inst.Id,
                            Paid_Amount__c = applyAmount,
                            Paid_Date__c = Date.today()
                        ));
                    }
                    
                    remaining -= applyAmount;
                    system.debug('inst-->'+inst);
                    installmentsToUpdateMap.put(inst.Id, inst);
                }
            }
        }
        
        if (!installmentsToUpdateMap.isEmpty()) {
            update installmentsToUpdateMap.values();
        }
        
        if (!lineItemsToInsert.isEmpty()) {
            insert lineItemsToInsert;
        }
    }
    /*public static void createContract(List<Opportunity> oppList,Map<Id, Opportunity> oldMap){

    List<Contract> contractsToInsert = new List<Contract>();

    for(Opportunity relatedOpp : oppList){

        Opportunity oldOpp = oldMap.get(relatedOpp.Id);

        if (relatedOpp.All_Charges_Paid__c == true &&
            oldOpp.All_Charges_Paid__c != relatedOpp.All_Charges_Paid__c) {

            Contract contract = new Contract();
            contract.Opportunity__c = relatedOpp.Id;
            contract.StartDate = Date.today();
            contract.ContractTerm = 2;
            contract.Unit__c = relatedOpp.Unit__c;
            contract.AccountId = relatedOpp.AccountId;
            contract.Building__c = relatedOpp.Unit__r.Building__c;
            contract.Project__c = relatedOpp.Unit__r.Project__c;

            contractsToInsert.add(contract);
            system.debug('contract--->'+contract);
            system.debug('relatedOpp.Unit__r.Building__c--->'+relatedOpp.Unit__r.Building__c);
            system.debug('relatedOpp.Unit__r.Project__c--->'+relatedOpp.Unit__r.Project__c);

        }
    }

    if(!contractsToInsert.isEmpty()){
        insert contractsToInsert;
    }
}*/

    public static void trackWonLostOpportunities(
    List<Opportunity> newList,
    Map<Id, Opportunity> oldMap
    ) {

        Set<Id> wonOppIds = new Set<Id>();
        Set<Id> lostOppIds = new Set<Id>();

        for (Opportunity newOpp : newList) {

            Opportunity oldOpp = oldMap.get(newOpp.Id);

            if ((oldOpp.StageName != 'Closed Won'
                && newOpp.StageName == 'Closed Won') || (oldOpp.StageName != 'Booking' && newOpp.StageName == 'Booking') || (oldOpp.Opportunity_Stage__c != 'Reserved' && newOpp.Opportunity_Stage__c == 'Reserved') || (oldOpp.StageName != 'Sold' && newOpp.StageName == 'Sold')) {

                wonOppIds.add(newOpp.Id);
            }
            if ((oldOpp.StageName != 'Closed Lost'
            && newOpp.StageName == 'Closed Lost') || (oldOpp.StageName != 'Lost'
            && newOpp.StageName == 'Lost') ||  (oldOpp.Opportunity_Stage__c != 'Trash'
            && newOpp.Opportunity_Stage__c == 'Trash')) {

            lostOppIds.add(newOpp.Id);
        }
        }

        if (!wonOppIds.isEmpty()) {
            FacebookConversionTracker.sendOpportunityWonConversion(wonOppIds);
        }

        if (!lostOppIds.isEmpty()) {
            FacebookConversionTracker.sendOpportunityLostConversion(lostOppIds);
        }
    }
}