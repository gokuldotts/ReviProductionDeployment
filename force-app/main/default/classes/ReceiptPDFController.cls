public class ReceiptPDFController {
    public String buyerName { get; set; }
    public String buyerEmail { get; set; }
    public String buyerPhone { get; set; }
    public String unitNo { get; set; }
    public String unitType { get; set; }
    public String project { get; set; } 
    public String receiptNo { get; set; } 
    public String paymentDate { get; set; } 
    public String paymentType { get; set; } 
    public Decimal paidAmount { get; set; } 
    public Decimal remainingAmount { get; set; } 
    
    public ReceiptPDFController() {
        Id receiptId = ApexPages.currentPage().getParameters().get('id');
        
        Receipt__c rec = [SELECT Id, Name,Opportunity__c,Amount__c,Payment_Date__c,Payment_Type__c FROM Receipt__c WHERE Id = :receiptId];
        paidAmount = rec.Amount__c;
        receiptNo = rec.Name;
        Date receiptDate = rec.Payment_Date__c;
        DateTime receiptDateTime = DateTime.newInstance(receiptDate, Time.newInstance(0, 0, 0, 0));
        paymentDate = receiptDateTime.format('dd-MMM-yyyy');
        paymentType = rec.Payment_Type__c;
        
        if (rec.Opportunity__c != null) {
            Opportunity opp = [SELECT Id, AccountId, Primary_Email__c, Unit__c,Total_Remaining_Amount__c  FROM Opportunity WHERE Id = :rec.Opportunity__c];
            buyerEmail = opp.Primary_Email__c;
            remainingAmount = opp.Total_Remaining_Amount__c;
            
            if (opp.AccountId != null) {
                Account acc = [SELECT Name, Primary_Mobile_Number__c,Primary_Mobile_Code__c FROM Account WHERE Id = :opp.AccountId];
                buyerName = acc.Name;
                buyerPhone = acc.Primary_Mobile_Code__c+acc.Primary_Mobile_Number__c;
            }
            
            if (opp.Unit__c != null) {
                Product2 unit = [SELECT Name, Unit_Type__c,Project__r.Name,Project__c FROM Product2 
                                 WHERE Id = :opp.Unit__c];
                unitNo = unit.Name;
                unitType = unit.Unit_Type__c;
                project = unit.Project__r.Name;
            }
        }
    }
}