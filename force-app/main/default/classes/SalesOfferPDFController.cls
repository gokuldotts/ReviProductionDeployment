public class SalesOfferPDFController {
    
    public Product2 unit { get; set; }
    public Opportunity opp { get; set; }
    
    public List<Payment_Plan__c> paymentPlans { get; set; }
    public Map<Id, List<Payment_Plan_Line__c>> paymentPlanLinesMap { get; set; }
    public List<Discount__c> discounts { get; set; }
    
    public String bannerImage { get; set; }
    public String projectName { get; set; }
    public Boolean isResidentialUnit { get; set; }
    
    public SalesOfferPDFController() {
        
        paymentPlans = new List<Payment_Plan__c>();
        paymentPlanLinesMap = new Map<Id, List<Payment_Plan_Line__c>>();
        
        String idsParam  = ApexPages.currentPage().getParameters().get('id');    // payment plan ids
        String unitId    = ApexPages.currentPage().getParameters().get('unit');  // unit id
        
        
        if (unitId != null) {
            String recordTypeName = [SELECT RecordType.Name FROM Product2 WHERE Id = :unitId LIMIT 1].RecordType.Name;
             isResidentialUnit = (recordTypeName == 'Residential Unit');
        }
        
        
        System.debug('idsParam (payment plans) --> ' + idsParam);
        System.debug('unitId --> ' + unitId);
        
        List<Id> paymentPlanIds = new List<Id>();
        
        if (String.isNotBlank(idsParam)) {
            for (String s : idsParam.split(',')) {
                if (String.isNotBlank(s)) {
                    paymentPlanIds.add(Id.valueOf(s.trim()));
                }
            }
        }
        
        System.debug('paymentPlanIds --> ' + paymentPlanIds);
        
        if (!paymentPlanIds.isEmpty()) {
            
            paymentPlans = [
                SELECT Id, Name
                FROM Payment_Plan__c
                WHERE Id IN :paymentPlanIds
            ];
            
            List<Payment_Plan_Line__c> allLines = [
                SELECT Id, Name, Percentage__c,Description__c, Days__c, Payment_Plan__c
                FROM Payment_Plan_Line__c
                WHERE Payment_Plan__c IN :paymentPlanIds
                ORDER BY Sequence_Number__c
            ];
            
            for (Payment_Plan_Line__c line : allLines) {
                if (!paymentPlanLinesMap.containsKey(line.Payment_Plan__c)) {
                    paymentPlanLinesMap.put(line.Payment_Plan__c, new List<Payment_Plan_Line__c>());
                }
                paymentPlanLinesMap.get(line.Payment_Plan__c).add(line);
            }
            
            System.debug('paymentPlanLinesMap --> ' + paymentPlanLinesMap);
        }
        
        if (String.isNotBlank(unitId)) {
            
            unit = [
                SELECT Name, Project__r.Name, Building__r.Name, Unit_Plan__c,
                Selling_Price__c, Floor__c, View__c, Direction__c, Unit_Type__c,
                Total_Area_SQ_M__c, Total_Area_SQ_FT__c,
                BALCONY_AREA_SQ_FT__c, FLAT_AREA_SQ_FT__c,Commercial_SQ_FT__c,Commercial_SQ_M__c
                FROM Product2
                WHERE Id = :unitId
                LIMIT 1
            ];
            
            projectName = unit.Project__r.Name;
        }
        
        if (unit != null) {
            List<Opportunity> oppList = [
                SELECT Id, Name, Total_Unit_Price__c
                FROM Opportunity
                WHERE Unit__c = :unit.Id
                AND StageName != 'Closed Lost'
                LIMIT 1
            ];
            
            if (!oppList.isEmpty()) {
                opp = oppList[0];
                discounts = [
                    SELECT Id, Name, Unit_Market_Price__c,
                    Discount_Amount__c, Unit_Market_Price_After_Discount__c
                    FROM Discount__c
                    WHERE Discount_Amount__c != null
                    AND Opportunity__c = :opp.Id
                ];
            }
            
            System.debug('discounts --> ' + discounts);
        }
        if (unit != null && String.isNotBlank(unit.Unit_Plan__c)) {
            String fileId;
            if (unit.Unit_Plan__c.contains('/d/') && unit.Unit_Plan__c.contains('/view')) {
                fileId = unit.Unit_Plan__c.substringBetween('/d/', '/view');
            }
            bannerImage = 'https://drive.usercontent.google.com/download?id=' + fileId + '&export=view&authuser=0';
            
            System.debug('bannerImage --> ' + bannerImage);
        }
    }
    
}