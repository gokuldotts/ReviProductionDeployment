public with sharing class CreateInstallmentController {    
    public class InstallmentWrapper {
        @AuraEnabled public Decimal totalunitPrice;
        @AuraEnabled public List<Payment_Plan_Line__c> paymentLineItems;
        
        
    }
    @AuraEnabled(cacheable=true)
    public static InstallmentWrapper getDetails(Id recordId) {
        system.debug('recordId-->'+recordId);
        if (recordId == null) {
            throw new AuraHandledException('Opportunity Id is required');
        }
        
        Opportunity opp = [SELECT Id,Payment_Plans__c,Total_Unit_Price__c, Name,Unit__c,Unit__r.Name,Unit__r.Total_Base_Price__c,Unit__r.Selling_Price__c,
                           Unit__r.Market_Price_Per_SQ_FT__c,Unit__r.Total_Area_SQ_FT__c FROM Opportunity WHERE Id = :recordId LIMIT 1];
        if(opp !=null){
            InstallmentWrapper wrap = new InstallmentWrapper();
            wrap.totalunitPrice  = opp.Total_Unit_Price__c;
            
            if(opp.Payment_Plans__c !=null){
                List<Payment_Plan_Line__c> paymentLineItems = [SELECT Id, Name, Percentage__c,Description__c, Days__c,Payment_Plan__c,Sequence_Number__c
                                                               FROM Payment_Plan_Line__c WHERE Payment_Plan__r.Name =:opp.Payment_Plans__c];
                system.debug('paymentLineItems-->'+paymentLineItems);
                system.debug('opp.Payment_Plans__c-->'+opp.Payment_Plans__c);
                wrap.paymentLineItems = paymentLineItems;
            }
            
            return wrap;
        }
        
        return null;
        
    }
    @AuraEnabled
    public static void saveDiscount(String oppId,List<Map<String, Object>> paymentLineItems) {
        List<Installment__c> instList = new List<Installment__c>();
        Map<Integer, Installment_Translation__mdt> seqToTranslationMap = new Map<Integer, Installment_Translation__mdt>();
        
        for (Installment_Translation__mdt mdt : [SELECT Arabic__c, English__c, Sequence__c FROM Installment_Translation__mdt]) {
            if (mdt.Sequence__c != null) {
                seqToTranslationMap.put(Integer.valueOf(mdt.Sequence__c), mdt);
            }
        }
        if(oppId !=null){
            List<Installment__c> installments = [SELECT Id,Grand_Total__c, Percentage__c,Name,Due_Date__c,Sequence_Number__c
                                                 FROM Installment__c WHERE Opportunity__c =:oppId];
            if(!installments.isEmpty()){
                delete installments;
            }
        }
        system.debug('paymentLineItems-->'+paymentLineItems);
        
        for (Map<String, Object> row : paymentLineItems) {
            Installment__c inst = new Installment__c();
            if(oppId!=null){
                inst.Opportunity__c = oppId;
            }
            
            if (row.containsKey('Amount__c') && row.get('Amount__c') != null) {
                inst.Grand_Total__c = (Decimal) row.get('Amount__c');
            }
            
            if (row.containsKey('Percentage__c') && row.get('Percentage__c') != null) {
                inst.Percentage__c = Decimal.valueOf(String.valueOf(row.get('Percentage__c')));
            }
            
            if (row.containsKey('Description__c') && row.get('Description__c') != null && row.get('Description__c') == 'Upon Handover') {
                inst.Name = String.valueOf(row.get('Description__c'));
                inst.Arabic_Installment_Name__c = 'عند التسليم';
            }
            
            if (row.containsKey('Name') && row.get('Name') != null && row.get('Name') == 'Upon Handover') {
                inst.Name = String.valueOf(row.get('Name'));
                inst.Arabic_Installment_Name__c = 'عند التسليم';
            }
            
            if (row.containsKey('Days__c') && row.get('Days__c') != null) {
                inst.Due_Date__c = Date.today().addDays(
                    Integer.valueOf(String.valueOf(row.get('Days__c')))
                );
            }
            if (row.containsKey('Due_Date__c') && row.get('Due_Date__c') != null) {
                inst.Due_Date__c = Date.valueOf(
                    String.valueOf(row.get('Due_Date__c'))
                );
            }
            
            
            if (row.containsKey('Sequence_Number__c') && row.get('Sequence_Number__c') != null) {
                inst.Sequence_Number__c = Integer.valueOf(
                    String.valueOf(row.get('Sequence_Number__c'))
                );
                if (seqToTranslationMap.containsKey(Integer.valueOf(String.valueOf(row.get('Sequence_Number__c')))) &&
                    (row.get('Description__c') != null && row.get('Description__c') != 'Upon Handover') ||
                    row.containsKey('Name') && row.get('Name') != null && row.get('Name') != 'Upon Handover'){
                        Installment_Translation__mdt mdt = seqToTranslationMap.get(Integer.valueOf(String.valueOf(row.get('Sequence_Number__c'))));
                        
                        inst.Arabic_Installment_Name__c  = mdt.Arabic__c;
                        inst.Name = mdt.English__c;
                    }
                
            }
            
            instList.add(inst);
        } 
        insert instList;
        List<Opportunity_Charge__c> relatedOppChargeList = new List<Opportunity_Charge__c>();
        List<Charge__c> allCharges = [SELECT Id,Name,ERES_Fee__c,Total_Amount_Incl_VAT__c,Amount__c, Charge_Type__c FROM Charge__c];
        List<Opportunity_Charge__c> existingCharges = [SELECT Id FROM Opportunity_Charge__c WHERE Opportunity__c =: oppId];
        if(!existingCharges.isEmpty()){
            delete existingCharges;
        }
        Opportunity opp = [SELECT Id, Unit_Amount__c, Payment_Type__c,Total_Unit_Price__c,Mortgage_Amount__c FROM Opportunity WHERE Id =:oppId];
            for (Charge__c charge : allCharges) {
                Decimal finalAmount = charge.Total_Amount_Incl_VAT__c;
                if (charge.Name == 'Initial Oqood Fees') {
                    finalAmount =  opp.Total_Unit_Price__c/100*4;
                }
                
                if (opp.Payment_Type__c == 'Cash' && charge.Charge_Type__c == 'Common Charge' || 
                        charge.Charge_Type__c == 'Cash Charge'){
                    relatedOppChargeList.add(new Opportunity_Charge__c(
                        Opportunity__c = opp.Id,
                        Charge__c = charge.Id,
                        Name = charge.Name,
                        Amount__c = finalAmount
                    )); 
                }
                if(opp.Payment_Type__c == 'Mortgage'){
                    if(charge.Charge_Type__c == 'Common Charge' || 
                        charge.Charge_Type__c == 'Mortgage Charge') {
                        finalAmount =  opp.Mortgage_Amount__c/100*0.25;
                    }
                    relatedOppChargeList.add(new Opportunity_Charge__c(
                        Opportunity__c = opp.Id,
                        Charge__c = charge.Id,
                        Name = charge.Name,
                        Amount__c = finalAmount
                    )); 
                }
            }
        if (!relatedOppChargeList.isEmpty()) {
            insert relatedOppChargeList;
        }
    }
}