public with sharing class DiscountController {    
    public class DiscountWrapper {
        @AuraEnabled public Id opportunityId;
        @AuraEnabled public Id discountId;
        @AuraEnabled public Id unitId;
        @AuraEnabled public String objectName;
        @AuraEnabled public String opportunityName;
        @AuraEnabled public String unitName;
        @AuraEnabled public Decimal basePrice;
        @AuraEnabled public Decimal marketPrice;
        @AuraEnabled public Decimal markertPricePerSQFT;
        @AuraEnabled public Decimal totalAreaSQFT;
        
        @AuraEnabled public Decimal fixedAmount;
        @AuraEnabled public Decimal fixedAmountTotal;
        @AuraEnabled public Decimal percentageDiscount;
        @AuraEnabled public Decimal percentageAmountTotal;
        @AuraEnabled public Decimal discountInSQFT;
        @AuraEnabled public Decimal sqftAmountTotal;
        @AuraEnabled public Decimal customerRequestedDiscount;
        @AuraEnabled public Decimal managementTotalDiscount;
        @AuraEnabled public Decimal balanceSpreadAvailable;
        @AuraEnabled public Decimal finalAgreedPricet;
        @AuraEnabled public String salesAgentComment;
        @AuraEnabled public String salesAdminComment;
        @AuraEnabled public DateTime responseWithIn;
        
        @AuraEnabled public List<Payment_Plan_Line__c> paymentLineItems;
        @AuraEnabled public List<Installment__c> installments;
        
        
    }
    @AuraEnabled(cacheable=true)
    public static DiscountWrapper getDetails(Id recordId) {
        system.debug('recordId-->'+recordId);
        if (recordId == null) {
            throw new AuraHandledException('Opportunity Id is required');
        }
        String objectName = recordId.getSObjectType().getDescribe().getName();
        
        if (objectName == 'Opportunity') {
            Opportunity opp = [SELECT Id,Payment_Plans__c, Name,Unit__c,Unit__r.Name,Unit__r.Total_Base_Price__c,Unit__r.Selling_Price__c,
                               Unit__r.Market_Price_Per_SQ_FT__c,Unit__r.Total_Area_SQ_FT__c FROM Opportunity WHERE Id = :recordId LIMIT 1];
            if(opp !=null){
                DiscountWrapper wrap = new DiscountWrapper();
                wrap.objectName  = 'Opportunity';
                wrap.opportunityId  = opp.Id;
                wrap.unitId = opp.Unit__c;
                wrap.opportunityName = opp.Name;
                wrap.unitName = opp.Unit__r.Name;
                wrap.basePrice  = opp.Unit__r.Total_Base_Price__c;
                wrap.marketPrice = opp.Unit__r.Selling_Price__c;
                wrap.markertPricePerSQFT  = opp.Unit__r.Market_Price_Per_SQ_FT__c;
                wrap.totalAreaSQFT = opp.Unit__r.Total_Area_SQ_FT__c;
                
                if(opp.Payment_Plans__c !=null){
                    List<Payment_Plan_Line__c> paymentLineItems = [SELECT Id, Name, Percentage__c,Description__c, Days__c,Payment_Plan__c,Sequence_Number__c
                                                                   FROM Payment_Plan_Line__c WHERE Payment_Plan__r.Name =:opp.Payment_Plans__c];
                    system.debug('paymentLineItems-->'+paymentLineItems);
                    system.debug('opp.Payment_Plans__c-->'+opp.Payment_Plans__c);
                    wrap.paymentLineItems = paymentLineItems;
                }
                
                
                return wrap;
            }
        }
        if(objectName == 'Discount__c'){
            Discount__c dis = [SELECT ID,Opportunity__c,Opportunity__r.Name,Unit__c ,Unit__r.Name,Unit_Base_Price__c,Unit_Market_Price__c,
                               Fixed_Discount_Amount__c,Total_Fixed_Discount_Amount__c,Percentage_Discount__c,Total_Percentage_Discount__c,
                               Discount_in_Sq_ft_Amount__c,Total_Discount_in_Sq_ft_Amount__c,Market_Price_Per_SQFT__c,Total_Area_SQFT__c,
                               Customer_Requested_Discount__c,Management_Total_Discount__c,Balance_spread_available__c,Final_Agreed_Price__c,
                               Sales_Agent_Comments__c,Response_with_In__c,Sales_Admin_Comments__c FROM Discount__c WHERE Id = :recordId LIMIT 1];
            
            if(dis !=null){
                DiscountWrapper wrap = new DiscountWrapper();
                wrap.objectName  = 'Discount__c';
                wrap.discountId  = dis.Id;
                wrap.opportunityId  = dis.Opportunity__c;
                wrap.unitId = dis.Unit__c;
                wrap.opportunityName = dis.Opportunity__r.Name;
                wrap.unitName = dis.Unit__r.Name;
                wrap.basePrice  = dis.Unit_Base_Price__c;
                wrap.marketPrice = dis.Unit_Market_Price__c;
                wrap.markertPricePerSQFT  = dis.Market_Price_Per_SQFT__c;
                wrap.totalAreaSQFT = dis.Total_Area_SQFT__c;
                wrap.fixedAmount = dis.Fixed_Discount_Amount__c;
                wrap.fixedAmountTotal = dis.Total_Fixed_Discount_Amount__c;
                wrap.percentageDiscount  = dis.Percentage_Discount__c;
                wrap.percentageAmountTotal = dis.Total_Percentage_Discount__c;
                wrap.discountInSQFT  = dis.Discount_in_Sq_ft_Amount__c;
                wrap.sqftAmountTotal = dis.Total_Discount_in_Sq_ft_Amount__c;
                wrap.customerRequestedDiscount = dis.Customer_Requested_Discount__c;
                wrap.managementTotalDiscount  = dis.Management_Total_Discount__c;
                wrap.balanceSpreadAvailable = dis.Balance_spread_available__c;
                wrap.finalAgreedPricet = dis.Final_Agreed_Price__c;
                wrap.salesAgentComment = dis.Sales_Agent_Comments__c;
                wrap.salesAdminComment = dis.Sales_Admin_Comments__c;
                wrap.responseWithIn = dis.Response_with_In__c;
                
                
                
                List<Installment__c> installments = [SELECT Id,Grand_Total__c, Percentage__c,Name,Due_Date__c,Sequence_Number__c
                                                     FROM Installment__c WHERE Opportunity__c =:dis.Opportunity__c];
                wrap.installments = installments;
                
                return wrap;
            }
            
        }
        return null;
        
    }
    
    
    @AuraEnabled
    public static void saveDiscount(Discount__c discount,List<Map<String, Object>> paymentLineItems) {
        List<Installment__c> instList = new List<Installment__c>();
        Map<Integer, Installment_Translation__mdt> seqToTranslationMap = new Map<Integer, Installment_Translation__mdt>();
        
        for (Installment_Translation__mdt mdt : [SELECT Arabic__c, English__c, Sequence__c FROM Installment_Translation__mdt]) {
            if (mdt.Sequence__c != null) {
                seqToTranslationMap.put(Integer.valueOf(mdt.Sequence__c), mdt);
            }
        }
        if(discount.Opportunity__c!=null){
            List<Installment__c> installments = [SELECT Id,Grand_Total__c, Percentage__c,Name,Due_Date__c,Sequence_Number__c
                                                 FROM Installment__c WHERE Opportunity__c =:discount.Opportunity__c];
            if(!installments.isEmpty()){
                delete installments;
            }
        }
        system.debug('paymentLineItems-->'+paymentLineItems);
        system.debug('discount-->'+discount);
        if (discount.Id == null) {
            insert discount;
        } else {
            update discount;
        }
        
        
        for (Map<String, Object> row : paymentLineItems) {
            Installment__c inst = new Installment__c();
            if(discount.Opportunity__c!=null){
                inst.Opportunity__c = discount.Opportunity__c;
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
    }
}