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
            
            if(newOpp.Unit__c != null && newOpp.StageName == 'Deal Closed' && newOpp.StageName!= oldMap.get(newOpp.Id).StageName){
                unit.Id = newOpp.Unit__c;
                unit.Unit_Status__c = 'Sold';
                unit.Sold_Price__c = newOpp.Total_Unit_Price__c;
                units.add(unit);
                
            }
            
            if(newOpp.Unit__c != null && newOpp.StageName == 'Deal Closed' && newOpp.StageName!= oldMap.get(newOpp.Id).StageName ){
                unit.Id = newOpp.Unit__c;
                unit.Unit_Status__c = 'Sold';
                units.add(unit);
            }
            if(newOpp.Unit__c != null && newOpp.StageName == 'Lost' && newOpp.StageName!= oldMap.get(newOpp.Id).StageName){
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
        id headOfSales;
        map<id,string> usersName = new map<id,string>();
        for (User u : [
            SELECT Id, Name,Profile.Name
            FROM User 
            WHERE (Profile.Name = 'Sales Admin'  or  Profile.Name = 'Sales Agent') AND IsActive = true ]) {
                if( u.Profile.Name == 'Sales Agent'){
                    usersName.put(u.id,u.Name);
                } else if (u.Name == 'Minel Fific'){
                    headOfSales = u.id;
                }
            }
        
        
        CustomNotificationType notificationType = [SELECT Id, DeveloperName FROM CustomNotificationType WHERE DeveloperName='BellNotification'];
        Set<Id> OppId = new Set<Id>();
        for (Opportunity newOpp : newOppList) {
            Id oldOwnerId = (oldMap != null && oldMap.containsKey(newOpp.Id) && oldMap.get(newOpp.Id) != null)? oldMap.get(newOpp.Id).OwnerId : null;
            if(newOpp.OwnerId != oldOwnerId){
                if(newOpp.Primary_Email__c!=null){
                    OppId.add(newOpp.id);
                }
                String OppName = String.isNotBlank(newOpp.Name) ? newOpp.Name : 'Opportunity';
                if (OppName.startsWith('null')) {
                    OppName = OppName.replace('null', '').trim();
                }
                /* Messaging.CustomNotification notification = new Messaging.CustomNotification();




notification.setTitle('New Opportunity Assigned');
// notification.setBody('Opportunity "' + OppName + '" has been assigned to'+ newOpp.Ownerid);
notification.setBody('Opportunity "' + newOpp.Name + '" has been assigned to you.');
notification.setNotificationTypeId(notificationType.Id);
notification.setTargetId(newOpp.Id);
Set<String> addressee = new Set<String>();
addressee.add(newOpp.OwnerId);
//addressee.addAll(salesAgentIds);
notification.send(addressee);
}
if(!OppId.isEmpty()){
sendEmail(OppId);
}*/
                Messaging.CustomNotification ownerNotification =new Messaging.CustomNotification();
                ownerNotification.setTitle('New Opportunity Assigned');
                ownerNotification.setBody( 'Opportunity "' + oppName +'" has been assigned to you.');
                ownerNotification.setNotificationTypeId( notificationType.Id );
                ownerNotification.setTargetId(newOpp.Id);
                ownerNotification.send( new Set<String>{ String.valueOf(newOpp.OwnerId) } );    
                
                if (newOpp.OwnerId != headOfSales) {
                    String ownerName = usersName.containsKey(newOpp.OwnerId) ? usersName.get(newOpp.OwnerId) : '';
                    system.debug('ownerName'+ownerName);
                    Messaging.CustomNotification salesNotification = new Messaging.CustomNotification();
                    salesNotification.setTitle('Opportunity Assignment Update');
                    salesNotification.setBody( 'Opportunity "' + oppName +'" has been assigned to ' + ownerName + '.');
                    salesNotification.setNotificationTypeId( notificationType.Id);
                    salesNotification.setTargetId(newOpp.Id);
                    salesNotification.send( new Set<String>{ String.valueOf(headOfSales) }  );
                }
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
            Messaging.sendEmail(mails);
        }
        
    }
   /* public static void sendEmailandNotification(List<Opportunity> newOppList, Map<Id, Opportunity> oldMap) {
        
        //  SOQL moved OUTSIDE the loop
        Set<String> salesAgentIds = new Set<String>();
        for (User u : [
            SELECT Id, Name 
            FROM User 
            WHERE Profile.Name = 'Sales Admin' 
            AND IsActive = true
        ]) {
            salesAgentIds.add(u.Id);
        }
        
        // SOQL moved OUTSIDE the loop
        CustomNotificationType notificationType = [
            SELECT Id, DeveloperName 
            FROM CustomNotificationType 
            WHERE DeveloperName = 'BellNotification'
            LIMIT 1
        ];
        
        Set<Id> OppId = new Set<Id>();
        List<Messaging.CustomNotification> notifications = new List<Messaging.CustomNotification>();
        
        for (Opportunity newOpp : newOppList) {
            Id oldOwnerId = (oldMap != null && oldMap.containsKey(newOpp.Id) && oldMap.get(newOpp.Id) != null)
                ? oldMap.get(newOpp.Id).OwnerId : null;
            
            if (newOpp.OwnerId != oldOwnerId) {
                if (newOpp.Primary_Email__c != null) {
                    OppId.add(newOpp.Id);
                }
                
                //  Notification logic stays in loop (no SOQL here, just object creation)
                Messaging.CustomNotification notification = new Messaging.CustomNotification();
                String OppName = String.isNotBlank(newOpp.Name) ? newOpp.Name : 'Opportunity';
                
                if (OppName.startsWith('null')) {
                    OppName = OppName.replace('null', '').trim();
                }
                
                notification.setTitle('New Opportunity Assigned');
                notification.setBody('Opportunity "' + OppName + '" has been assigned to ' + newOpp.OwnerId);
                notification.setNotificationTypeId(notificationType.Id);
                notification.setTargetId(newOpp.Id);
                
                Set<String> addressee = new Set<String>();
                addressee.add(newOpp.OwnerId);
                addressee.addAll(salesAgentIds);
                notification.send(addressee);
            }
        }
        
        // sendEmail called ONCE outside the loop with the full Set
        if (!OppId.isEmpty()) {
            sendEmail(OppId);
        }
    }
    
    public static void sendEmail(Set<Id> OppId) {
        if (OppId == null || OppId.isEmpty()) return;
        
        // These SOQLs fire only ONCE now
        EmailTemplate mailTemplate = [ SELECT Id, DeveloperName, Name, Subject, HtmlValue, Body 
                                       FROM EmailTemplate
                                       WHERE Name = 'Opportunity Customer Assignment Template' 
                                       LIMIT 1
       								  ];
        
        List<Opportunity> oppList = [
                                    SELECT Id, Name, Account_Name__c, Primary_Email__c, 
                                    Owner_Email__c, Owner_Name__c, Owner_Phone__c 
                                    FROM Opportunity 
                                    WHERE Id IN :OppId
      							    ];
        
        List<Messaging.SingleEmailMessage> mails = new List<Messaging.SingleEmailMessage>();
        
        for (Opportunity opp : oppList) {
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setToAddresses(new List<String>{opp.Primary_Email__c});
            mail.setCcAddresses(new List<String>{opp.Owner_Email__c});
            mail.setSubject(mailTemplate.Subject);
            mail.setHtmlBody(getDynamicBody(mailTemplate.HtmlValue, opp));
            mail.setWhatId(opp.Id);
            mail.setSaveAsActivity(true);
            mails.add(mail);
        }*/
        
        /*if (!mails.isEmpty()) {
            Messaging.sendEmail(mails);
        }*/
       /* try {
            if (!mails.isEmpty()) {
                Messaging.SendEmailResult[] results = Messaging.sendEmail(mails);
                List<String> emailErrors = new List<String>();
                for (Messaging.SendEmailResult result : results) {
                    if (!result.isSuccess()) {
                        emailErrors.add(result.getErrors()[0].getMessage());
                    }
                }
                if (!emailErrors.isEmpty()) {
                    System.debug('EMAIL ERROR: ' + String.join(emailErrors, ', '));
                }
            }
            
        } catch (Exception e) {
            System.debug('EMAIL EXCEPTION: ' + e.getMessage());
        }
    }*/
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
    public static void syncOpportunityStage(List<Opportunity> oppList) {
    for (Opportunity opp : oppList) {
        if (opp.Opportunity_Stage__c == 'Trash') {
            opp.StageName = 'Closed Lost';
        }
    }
}
    
    /*public static void assignCRM(List<Opportunity> opps, Map<Id, Opportunity> oldMap) {
        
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
    }*/
    public static void assignCRM(List<Opportunity> opps, Map<Id, Opportunity> oldMap) { //Updated By Ravindra
        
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
            
            if ((o.StageName == 'Booking' && o.StageName != oldOpp.StageName)||
                (o.Assign_To_CRM_Admin__c == true &&
                 oldOpp.Assign_To_CRM_Admin__c == false)) {
                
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
                     
                o.Assign_To_CRM_Admin__c = false;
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
   /* public static void handleCommission(List<Opportunity> newList, Map<Id, Opportunity> oldMap) { //created By Ravindra
        
        try {
            if (newList == null || newList.isEmpty()) return;
            
            Set<Id> oppIds = new Set<Id>();
            
            for (Opportunity opp : newList) {
                
                if (opp == null || opp.Id == null) continue;
                
                Opportunity oldOpp = (oldMap != null) ? oldMap.get(opp.Id) : null;
                
                Boolean isMovedToReserved =  opp.StageName == 'Reserved' && (oldOpp == null || oldOpp.StageName != 'Reserved');
                
                System.debug('Stage Check → old: ' + (oldOpp != null ? oldOpp.StageName : 'NULL') +  ' new: ' + opp.StageName + ' result: ' + isMovedToReserved);
                
                if (isMovedToReserved) {
                    oppIds.add(opp.Id);
                }
            }
            
            if (oppIds.isEmpty()) return;
            
            processCommissionRecords(oppIds);
            
        } catch (Exception e) {
            System.debug('ERROR handleCommission: ' + e.getMessage());
        }
    }*/
     public static void handleCommission(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
        
        try {
            
            if (newList == null || newList.isEmpty()) {
                return;
            }
            
            Set<Id> oppIds = new Set<Id>();
            
            for (Opportunity opp : newList) {
                
                if (opp == null || opp.Id == null) {
                    continue;
                }
                
                Opportunity oldOpp = oldMap != null ? oldMap.get(opp.Id) : null;
                
                Boolean isMovedToBooking =  opp.StageName == 'Booking' && (oldOpp == null || oldOpp.StageName != 'Booking');
                
                Boolean isMovedToReserved = opp.StageName == 'Reserved' && (oldOpp == null || oldOpp.StageName != 'Reserved');
                
                System.debug(
                    'Old Stage: ' + (oldOpp != null ? oldOpp.StageName : 'NULL') +
                    ' | New Stage: ' + opp.StageName +
                    ' | Booking: ' + isMovedToBooking +
                    ' | Reserved: ' + isMovedToReserved
                );
                
                // Create commission when:
                // 1. Opportunity moves to Booking
                // 2. Opportunity directly moves to Reserved
                if (isMovedToBooking || isMovedToReserved) {
                    oppIds.add(opp.Id);
                }
            }
            
            if (!oppIds.isEmpty()) {
                processCommissionRecords(oppIds);
            }
            
        } catch (Exception e) {
            System.debug('ERROR handleCommission: ' + e.getMessage());
        }
    }
    public static void processCommissionRecords(Set<Id> oppIds) {
        
        try {
            if (oppIds == null || oppIds.isEmpty()) return;
            
            List<Opportunity> opps = [
                SELECT Id, Broker__c, CreatedById, OwnerId,
                Agent_Commission__c, Broker_Commission__c, Sales_Admin_Commission__c,
                Sale_Type__c,
                Broker_Agent_Name_UnRegistered__c, Broker_Agent_Name__c,
                Sales_Agent__c,
                Sales_Agent__r.Profile.Name
                FROM Opportunity
                WHERE (Sales_Agent__r.Profile.Name = 'Sales Agent' OR Sales_Agent__r.Profile.Name = 'Sales Admin') AND Id IN :oppIds
            ];
            
            if (opps.isEmpty()) return;
            
            List<Commission_Structure__c> structures = [
                SELECT Id, Name, Commission__c, Sales_Type__c
                FROM Commission_Structure__c
            ];
            
            if (structures.isEmpty()) return;
            
            //  EXISTING MAP (DB RECORDS)
            Map<String, Sales_Commission__c> existingMap = new Map<String, Sales_Commission__c>();
            
            for (Sales_Commission__c sc : [
                SELECT Id, Opportunity__c, Commission_Structure__c
                FROM Sales_Commission__c
                WHERE Opportunity__c IN :oppIds
            ]) {
                existingMap.put(getKey(sc.Opportunity__c, sc.Commission_Structure__c), sc);
            }
            
            List<Sales_Commission__c> newComms = new List<Sales_Commission__c>();
            List<Opportunity> oppsToUpdate = new List<Opportunity>();
            
            for (Opportunity opp : opps) {
                
                Boolean isRegisteredBroker = (opp.Broker_Agent_Name__c != null) || (opp.Broker__c != null);
                Boolean isUnregisteredBroker = opp.Broker_Agent_Name_UnRegistered__c != null;
                
                Boolean isAdminLead = (
                    opp.Sales_Agent__c != null &&
                    opp.Sales_Agent__r != null &&
                    opp.Sales_Agent__r.Profile.Name == 'Sales Admin'
                );
                System.debug('isAdminLead => ' + isAdminLead);
                
                for (Commission_Structure__c cs : structures) {
                    
                    if (cs == null || cs.Name == null || cs.Sales_Type__c == null) continue;
                    
                    String key = getKey(opp.Id, cs.Id);
                    
                    // ================= INDIRECT =================
                    if (cs.Sales_Type__c == 'Broker' && opp.Sale_Type__c == 'Broker') {
                        
                        if (
                            (isRegisteredBroker && cs.Name.contains('Registered Revi Broker')) ||
                            (isUnregisteredBroker && cs.Name.contains('Unregistered Revi Broker')) ||
                            cs.Name.contains('Broker Involved Commission')
                        ) {
                            applyCommission(opp, cs);
                            
                            if (!existingMap.containsKey(key)) {
                                Sales_Commission__c rec = createCommissionRecord(opp, cs);
                                newComms.add(rec);
                                existingMap.put(key, rec); // IMPORTANT
                            }
                        }
                    }
                    
                    // ================= DIRECT =================
                    else if (opp.Sale_Type__c == 'Direct' && cs.Sales_Type__c == 'Direct') {
                        
                        if (isAdminLead) {
                            if (cs.Name.contains('Self Sales')) {
                                applyCommission(opp, cs);
                                
                                if (!existingMap.containsKey(key)) {
                                    Sales_Commission__c rec = createCommissionRecord(opp, cs);
                                    newComms.add(rec);
                                    existingMap.put(key, rec); //IMPORTANT
                                }
                            }
                        }
                        else {
                            if (cs.Name.contains('Revi Sales Agent') || cs.Name.contains('Head of Sales Direct Commission') ) {
                                applyCommission(opp, cs);
                                
                                if (!existingMap.containsKey(key)) {
                                    Sales_Commission__c rec = createCommissionRecord(opp, cs);
                                    newComms.add(rec);
                                    existingMap.put(key, rec); // IMPORTANT
                                }
                            }
                        }
                    }
                }
                
                oppsToUpdate.add(opp);
            }
            
            if (!oppsToUpdate.isEmpty()) update oppsToUpdate;
            if (!newComms.isEmpty()) insert newComms;
            
        } catch (Exception e) {
            System.debug('ERROR processCommissionRecords: ' + e.getMessage());
        }
    }
    private static String getKey(Id oppId, Id csId) {
        return String.valueOf(oppId) + '-' + String.valueOf(csId);
    }
    private static void applyCommission(Opportunity opp, Commission_Structure__c cs) {
        
        if (cs == null || cs.Name == null || cs.Commission__c == null) return;
        
        String name = cs.Name;
        
        if (name.contains('Revi Sales Agent')) {
            opp.Agent_Commission__c = cs.Commission__c;
        }
        else if (name.contains('Head of Sales')) {
            opp.Sales_Admin_Commission__c = cs.Commission__c;
        }
        else if (name.contains('Broker')) {
            opp.Broker_Commission__c = cs.Commission__c;
        }
    }
    private static Sales_Commission__c createCommissionRecord(Opportunity opp, Commission_Structure__c cs) {
        
        return new Sales_Commission__c(
            Opportunity__c = opp.Id,
            Role__c = getRole(cs.Name),
            Status__c = 'Pending',
            Commission_Type__c = 'Percentage',
            Commission_Structure__c = cs.Id
        );
    }
    private static String getRole(String name) {
        
        if (String.isBlank(name)) return null;
        
        if (name.contains('Agent')) return 'Agent';
        if (name.contains('Head')) return 'Head of Sales';
        if (name.contains('Broker')) return 'Broker';
        
        return null;
    }
     public static void handleCRMAdminUpdate(List<Opportunity> newOpps, Map<Id, Opportunity> oldMap) {
        Set<Id> accountIds = new Set<Id>();

        for (Opportunity opp : newOpps) {
            if (opp.AccountId == null) continue;

            Boolean isInsert = (oldMap == null || !oldMap.containsKey(opp.Id));
            Boolean valueChanged = !isInsert &&  (opp.CRM_Admin__c != oldMap.get(opp.Id).CRM_Admin__c);

            if (opp.CRM_Admin__c != null && (isInsert || valueChanged)) {
                accountIds.add(opp.AccountId);
            }
            if (!isInsert && valueChanged && opp.CRM_Admin__c == null) {
                accountIds.add(opp.AccountId);
            }
        }

        if (accountIds.isEmpty()) return;
        List<Opportunity> latestOpps = [
            SELECT Id, AccountId, CRM_Admin__c, LastModifiedDate
            FROM Opportunity
            WHERE AccountId IN :accountIds
              AND CRM_Admin__c != null
            ORDER BY AccountId, LastModifiedDate DESC
        ];

        Map<Id, Id> accountToCRMAdmin = new Map<Id, Id>();

        for (Opportunity opp : latestOpps) {
            if (!accountToCRMAdmin.containsKey(opp.AccountId)) {
                accountToCRMAdmin.put(opp.AccountId, opp.CRM_Admin__c);
            }
        }
        for (Id accId : accountIds) {
            if (!accountToCRMAdmin.containsKey(accId)) {
                accountToCRMAdmin.put(accId, null);
            }
        }
        List<Account> accountsToUpdate = new List<Account>();

        for (Id accId : accountToCRMAdmin.keySet()) {
            accountsToUpdate.add(new Account(
                Id = accId,
                CRM_Admin__c = accountToCRMAdmin.get(accId)
            ));
        }

        if (!accountsToUpdate.isEmpty()) {
            update accountsToUpdate;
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
            
            if (oldOpp.StageName != 'Closed Won'
                && newOpp.StageName == 'Closed Won') {
                    
                    wonOppIds.add(newOpp.Id);
                }
            if (oldOpp.StageName != 'Closed Lost'
                && newOpp.StageName == 'Closed Lost') {
                    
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