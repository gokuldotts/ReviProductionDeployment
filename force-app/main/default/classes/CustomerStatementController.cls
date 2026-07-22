public class CustomerStatementController {
    
    public Opportunity opp { get; set; }
    public List<StatementWrapper> statementList { get; set; }
    public Decimal totalReceivable { get; set; }
    public Decimal totalReceived { get; set; }
    public Decimal finalBalance { get; set; }
    
    public CustomerStatementController() {
        //   if(ApexPages.currentPage().getParameters() .get('download') == 'true' ) {
        //    ApexPages.currentPage().getHeaders().put( 'Content-Disposition', 'attachment; filename= xyz.pdf' );
        //    }
        
        Id opportunityId = ApexPages.currentPage().getParameters().get('id');
        
        opp = [
            SELECT Id,Name,
            Booking_Due_Date__c,
            Unit__c,
            Account.Name,
            Unit__r.Name,
            Unit__r.Building__r.Name,
            Unit__r.Project__r.Name,
            Booking_Amount__c,
            Reservation_Date__c,
            Reservation_Amount__c,
            Total_Unit_Price__c
            FROM Opportunity
            WHERE Id = :opportunityId
        ];
         if (ApexPages.currentPage().getParameters().get('download') == 'true') {

        String fileName = 'Customer Statement - ' + opp.Name + '.pdf';

        ApexPages.currentPage().getHeaders().put(
            'Content-Disposition',
            'attachment; filename="' + fileName + '"'
        );
    }
        
        statementList = new List<StatementWrapper>();
        
        List<Installment__c> installments = [
            SELECT Name, Grand_Total__c, Due_Date__c
            FROM Installment__c
            WHERE Opportunity__c = :opportunityId
            AND Sequence_Number__c != 0
        ];
        
        Integer installmentCount = installments.size();
        
        // ==========================================
        // NO INSTALLMENTS
        // ==========================================
        if (installmentCount == 0) {
            
            statementList.add(new StatementWrapper(
                null,
                'Total value',
                opp.Total_Unit_Price__c,
                0.0,
                0
            ));
            
            for (Receipt__c rec : [
                SELECT Payment_Date__c, Amount__c
                FROM Receipt__c
                WHERE Opportunity__c = :opportunityId
                AND Type__c = 'Booking'
                ORDER BY Payment_Date__c ASC
            ]) {
                statementList.add(new StatementWrapper(
                    rec.Payment_Date__c,
                    'Booking Payment',
                    0.0,
                    rec.Amount__c,
                    2
                ));
            }
            
            for (Receipt__c rec : [
                SELECT Payment_Date__c, Amount__c
                FROM Receipt__c
                WHERE Opportunity__c = :opportunityId
                AND Type__c = 'Reservation'
                ORDER BY Payment_Date__c ASC
            ]) {
                statementList.add(new StatementWrapper(
                    rec.Payment_Date__c,
                    'Reservation Payment',
                    0.0,
                    rec.Amount__c,
                    4
                ));
            }
        }
        
        // ==========================================
        // IF ONLY 1 INSTALLMENT
        // ==========================================
       /* else if (installmentCount == 1) {
            
            statementList.add(new StatementWrapper(
                null,
                'Total value',
                opp.Total_Unit_Price__c,
                0.0,
                0
            ));
            
            for (Receipt__c rec : [
                SELECT Payment_Date__c, Amount__c, Type__c
                FROM Receipt__c
                WHERE Opportunity__c = :opportunityId
                ORDER BY Payment_Date__c ASC
            ]) {
                statementList.add(new StatementWrapper(
                    rec.Payment_Date__c,
                    rec.Type__c + ' Payment',
                    0.0,
                    rec.Amount__c,
                    1
                ));
            }
        }*/
        
        // ==========================================
        // MORE THAN 1 INSTALLMENT
        // ==========================================
        else {
            
            if (opp.Booking_Amount__c != null) {
                statementList.add(new StatementWrapper(
                    opp.Booking_Due_Date__c,
                    'Booking',
                    opp.Booking_Amount__c,
                    0.0,
                    1
                ));
            }
            
            for (Receipt__c rec : [
                SELECT Payment_Date__c, Amount__c
                FROM Receipt__c
                WHERE Opportunity__c = :opportunityId
                AND Type__c = 'Booking'
                ORDER BY Payment_Date__c ASC
            ]) {
                statementList.add(new StatementWrapper(
                    rec.Payment_Date__c,
                    'Booking Payment',
                    0.0,
                    rec.Amount__c,
                    2
                ));
            }
            
            if (opp.Reservation_Amount__c != null) {
                statementList.add(new StatementWrapper(
                    opp.Reservation_Date__c,
                    'Reservation',
                    opp.Reservation_Amount__c,
                    0.0,
                    3
                ));
            }
            
            for (Receipt__c rec : [
                SELECT Payment_Date__c, Amount__c
                FROM Receipt__c
                WHERE Opportunity__c = :opportunityId
                AND Type__c = 'Reservation'
                ORDER BY Payment_Date__c ASC
            ]) {
                statementList.add(new StatementWrapper(
                    rec.Payment_Date__c,
                    'Reservation Payment',
                    0.0,
                    rec.Amount__c,
                    4
                ));
            }
            
            // ==========================================
            // CHARGES
            // ==========================================
            for (Opportunity_Charge__c ch : [
                SELECT Charge__r.Name, Amount__c
                FROM Opportunity_Charge__c
                WHERE Opportunity__c = :opportunityId
                AND Is_Charges_Paid__c = true
            ]) {
                statementList.add(new StatementWrapper(
                    null,
                    ch.Charge__r.Name,
                    ch.Amount__c,
                    0.0,
                    5
                ));
            }
            
            for (Receipt__c rec : [
                SELECT Payment_Date__c, Amount__c
                FROM Receipt__c
                WHERE Opportunity__c = :opportunityId
                AND Type__c = 'Charges'
                ORDER BY Payment_Date__c ASC
            ]) {
                statementList.add(new StatementWrapper(
                    rec.Payment_Date__c,
                    'Charges Payment',
                    0.0,
                    rec.Amount__c,
                    6
                ));
            }
            
            // ==========================================
            // INSTALLMENTS
            // ==========================================
            Boolean isFirst = true;
            
            for (Installment__c inst : installments) {
                
                Decimal amount = inst.Grand_Total__c;
                
                if (isFirst && opp.Reservation_Amount__c == null && opp.Booking_Amount__c != null) {
                    amount = amount - opp.Booking_Amount__c;
                    isFirst = false;
                }
                
                Integer pr = 7;
                
                if (inst.Name != null && inst.Name.toLowerCase().contains('handover')) {
                    pr = 8;
                }
                
                statementList.add(new StatementWrapper(
                    inst.Due_Date__c,
                    inst.Name,
                    amount,
                    0.0,
                    pr
                ));
            }
            
            for (Receipt__c rec : [
                SELECT Payment_Date__c, Amount__c
                FROM Receipt__c
                WHERE Opportunity__c = :opportunityId
                AND Type__c = 'Installment'
                ORDER BY Payment_Date__c ASC
            ]) {
                statementList.add(new StatementWrapper(
                    rec.Payment_Date__c,
                    'Installment Payment',
                    0.0,
                    rec.Amount__c,
                    7
                ));
            }
        }
        
        // ==========================================
        // SORT
        // ==========================================
        statementList.sort();
        
        Decimal runningBalance = 0;
        totalReceivable = 0;
        totalReceived = 0;
        
        for (StatementWrapper row : statementList) {
            
            Decimal debit = row.receivable != null ? row.receivable : 0;
            Decimal credit = row.received != null ? row.received : 0;
            
            totalReceivable += debit;
            totalReceived += credit;
            
            runningBalance = runningBalance + debit - credit;
            row.balance = runningBalance;
        }
        
        finalBalance = runningBalance;
    }
    
    public class StatementWrapper implements Comparable {
        
        public Date statementDate { get; set; }
        public String particulars { get; set; }
        public Decimal receivable { get; set; }
        public Decimal received { get; set; }
        public Decimal balance { get; set; }
        public Integer priority { get; set; }
        
        public StatementWrapper(Date dt, String part, Decimal recbl, Decimal recvd, Integer pr) {
            statementDate = dt;
            particulars = part;
            receivable = recbl;
            received = recvd;
            balance = 0;
            priority = pr;
        }
        
        public Integer compareTo(Object obj) {
            StatementWrapper other = (StatementWrapper)obj;
            
            if (this.priority < other.priority) return -1;
            if (this.priority > other.priority) return 1;
            
            if (this.statementDate == null && other.statementDate == null) return 0;
            if (this.statementDate == null) return -1;
            if (other.statementDate == null) return 1;
            
            if (this.statementDate < other.statementDate) return -1;
            if (this.statementDate > other.statementDate) return 1;
            
            return 0;
        }
    }
    
     @AuraEnabled(cacheable=true)
    public static List<OpportunityWrapper> getOpportunityRecords(String searchKey) {

        String query = 'SELECT Id, Name, Account.Name, Primary_Email__c, StageName, Unit_Number__c,	Sales_Agent__r.Name ' +
                       'FROM Opportunity ';
        if(String.isNotBlank(searchKey)) {
            query += 'WHERE Name LIKE \'%' + String.escapeSingleQuotes(searchKey) + '%\' ' + 'OR Unit_Number__c LIKE \'%' +
        String.escapeSingleQuotes(searchKey) +
        '%\' ';
        }

        query += 'ORDER BY CreatedDate DESC';

        List<Opportunity> oppList = Database.query(query);

        List<OpportunityWrapper> wrapperList = new List<OpportunityWrapper>();

        for(Opportunity opp : oppList){

            OpportunityWrapper wrap = new OpportunityWrapper();
            wrap.oppId = opp.Id;
            wrap.opportunityName = opp.Name;
            wrap.accountName = opp.Account != null ? opp.Account.Name : '';
            wrap.primaryEmail = (String)opp.get('Primary_Email__c');
            wrap.DealStatus = (String)opp.get('StageName');
            wrap.unitNumber = (String)opp.get('Unit_Number__c');
            wrap.salesAgent = opp.Sales_Agent__r.Name;

            wrapperList.add(wrap);
        }

        return wrapperList;
    }
@AuraEnabled
public static Map<String, String> generateAndSavePDF(Id opportunityId, String oppName) {
    try {
        PageReference pdfPage = Page.CustomerStatement;
        pdfPage.getParameters().put('id', opportunityId);

        Blob pdfBlob = Test.isRunningTest()
            ? Blob.valueOf('Test PDF')
            : pdfPage.getContentAsPDF();

        ContentVersion cv = new ContentVersion();
        cv.Title = 'Customer Statement - ' + oppName + '.pdf';
        cv.PathOnClient = 'CustomerStatement.pdf';
        cv.VersionData = pdfBlob;
        cv.IsMajorVersion = true;
        insert cv;

        cv = [
            SELECT Id, ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
            LIMIT 1
        ];

        ContentDocumentLink cdl = new ContentDocumentLink();
        cdl.ContentDocumentId = cv.ContentDocumentId;
        cdl.LinkedEntityId = opportunityId;
        cdl.ShareType = 'V';
        cdl.Visibility = 'AllUsers';
        insert cdl;

        ContentDistribution dist = new ContentDistribution();
        dist.Name = 'Customer Statement - ' + oppName + '.pdf';
        dist.ContentVersionId = cv.Id;
        dist.PreferencesAllowViewInBrowser = true;
        dist.PreferencesLinkLatestVersion = true;
        dist.PreferencesNotifyOnVisit = false;
        dist.PreferencesPasswordRequired = false;
        dist.PreferencesAllowOriginalDownload = true;
        insert dist;

        dist = [
            SELECT Id, DistributionPublicUrl, ContentDownloadUrl
            FROM ContentDistribution
            WHERE Id = :dist.Id
            LIMIT 1
        ];

        if (String.isBlank(dist.ContentDownloadUrl)) {
            throw new AuraHandledException(
                'Public download URL was not generated. Please enable Content Delivery and try again.'
            );
        }

        Map<String, String> result = new Map<String, String>();
        result.put('publicUrl', dist.DistributionPublicUrl);
        result.put('publicDownloadUrl', dist.ContentDownloadUrl);
        result.put('contentVersionId', cv.Id);
        result.put('contentDocumentId', cv.ContentDocumentId);

        return result;

    } catch (AuraHandledException e) {
        throw e;
    } catch (Exception e) {
        throw new AuraHandledException('Unable to generate Customer Statement PDF: ' + e.getMessage());
    }
}
    @AuraEnabled
    public static void deleteFile(Id contentDocumentId) {
    delete [SELECT Id FROM ContentDocument WHERE Id = :contentDocumentId];
    }

public class OpportunityWrapper {

    @AuraEnabled public Id oppId;
    @AuraEnabled public String opportunityName;
    @AuraEnabled public String accountName;
    @AuraEnabled public String primaryEmail;
    @AuraEnabled public String DealStatus;
    @AuraEnabled public String unitNumber;
    @AuraEnabled public String salesAgent;
}
}