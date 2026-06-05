public class BrokerNOCController {
    
    // Properties that will be used in the Visualforce page
    public String referenceNumber { get; set; }
    public String companyName { get; set; }
    public String projectName { get; set; }
    public List<UnitWrapper> unitList { get; set; }
    public static Id brokerId { get; set; }
    
    // Alternative constructor with Quote ID (for production use)
    public BrokerNOCController() {
        // Get the Quote record
    brokerId= ApexPages.currentPage().getParameters().get('id'); 
        
        String action = ApexPages.currentPage().getParameters().get('action');


        Broker__c quoteRecord;
        // Query full Quote details with related records
        quoteRecord = [
            SELECT Id, Name, Project_Name__c,Email__c, Status__c
            FROM Broker__c 
            WHERE Id = :brokerId 
            LIMIT 1
        ];

        // Populate fields from Quote
        // referenceNumber;
        /*String.isNotBlank(quoteRecord.Reference_Number__c) 
                         ? quoteRecord.Reference_Number__c 
                         : 'MBR/NOC/' + quoteRecord.QuoteNumber;*/
        
        companyName = quoteRecord.Name;
        System.debug(companyName);
        projectName = String.isNotBlank(quoteRecord.Project_Name__c) 
                     ? quoteRecord.Project_Name__c 
                     : 'MAS Barsha Residency';
        
        // Load Quote Line Items as units
        loadUnitsFromQuote(projectName);
    }
    

    
    // Method to load units from Quote Line Items
    private void loadUnitsFromQuote(String projectName) {
        unitList = new List<UnitWrapper>();
        
        // Query Quote Line Items
        List<Product2> lineItems = [
            SELECT Id, Name,
                   Unit_Type__c, Selling_Price__c,Project__r.Name
            FROM Product2 
            WHERE Project__r.Name = :projectName AND Unit_Status__c ='Available'
        ];
        
        for (Product2 item : lineItems) {
            String unitType = String.isNotBlank(item.Unit_Type__c) 
                            ? item.Unit_Type__c 
                            : item.Name;
            
            String unitNumber = String.isNotBlank(item.Name) 
                              ? item.Name 
                              : 'Unit';
            
            String price = 'AED '+String.valueOf(item.Selling_Price__c.format());
            
            unitList.add(new UnitWrapper(unitType, unitNumber, price));
        }
        
        // If no line items, add default samples
        if (unitList.isEmpty()) {
            unitList.add(new UnitWrapper('One bed', 'Unit', 'AED 1,898,000'));
            unitList.add(new UnitWrapper('Two bed', 'Unit', 'AED 2,949,000'));
        }
    }
    
    // Wrapper class for unit data
    public class UnitWrapper {
        public String unitType { get; set; }
        public String unitNumber { get; set; }
        public String price { get; set; }
        
        public UnitWrapper(String unitType, String unitNumber, String price) {
            this.unitType = unitType;
            this.unitNumber = unitNumber;
            this.price = price;
        }
    }
    
    // Method to format currency (if needed)
    public static String formatCurrency(Decimal amount) {
        if (amount == null) return 'AED 0';
        
        String formatted = amount.format();
        return 'AED ' + formatted;
    }

    public static void updateBrokerStatus(){
        Broker__c broker = [
            SELECT Id, Status__c
            FROM Broker__c 
            WHERE Id = :brokerId 
            LIMIT 1
        ];
        broker.Status__c = 'NOC Generated';
        Database.update(broker, false);
    }
}