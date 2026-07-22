public class PropertyFiltersController {
	
    @AuraEnabled(cacheable=true)
    public static List<Product2> getFilteredProducts(String projectId,String buildingId,String unitStatus,String floor,String view, String direction,String selectedPropertyType,String selectedOptions1,String selectedOptions2,String selectedUnitType,String selectedUnitName){
        String query = 'SELECT Id, Name,View__c,Direction__c,Unit_Type__c,Total_Area_SQ_FT__c,Total_Area_SQ_M__c, Unit_Status__c, Floor__c, No_of_Bedroom__c, No_of_Balcony__c,Option_1__c,Option_2__c,Selling_Price__c,Unit_Plan__c FROM Product2 WHERE Id !=null';
        system.debug('selectedUnitName'+selectedUnitName);
        if (String.isNotBlank(selectedUnitName)){
            query += ' AND Name = :selectedUnitName';
        }

        if (String.isNotBlank(selectedUnitType)){
            query += ' AND Unit_Type__c = :selectedUnitType';
        }
        if (String.isNotBlank(selectedOptions1)){
            query += ' AND Option_1__c = :selectedOptions1';
        }
        if (String.isNotBlank(selectedOptions2)){
            query += ' AND Option_2__c = :selectedOptions2';
        }
        if (String.isNotBlank(selectedPropertyType)){
            query += ' AND RecordTypeId = :selectedPropertyType';
        }
        if (String.isNotBlank(projectId)){
            query += ' AND Project__c = :projectId';
        }
        if (String.isNotBlank(buildingId)) {
            query += ' AND Building__c = :buildingId';
        }
        if (String.isNotBlank(unitStatus)) {
            query += ' AND Unit_Status__c = :unitStatus';
        }
        if (String.isNotBlank(floor)) {
            query += ' AND Floor__c = :floor';
        }
        if (String.isNotBlank(view)) {
            query += ' AND View__c = :view';
        }
        if (String.isNotBlank(direction)) {
        query += ' AND Direction__c INCLUDES (\'' + String.escapeSingleQuotes(direction.trim()) + '\')';
        }
        system.debug('query-->'+query);
        return Database.query(query);
    }
     @AuraEnabled(cacheable=true)
    public static String getUserProfileName() {
        return [
            SELECT Profile.Name
            FROM User
            WHERE Id = :UserInfo.getUserId()
        ].Profile.Name;
    }
    
    @AuraEnabled(cacheable=true)
    public static FilterOptionsWrapper loadAllFilterOptions(){
        FilterOptionsWrapper wrap = new FilterOptionsWrapper();
        
        wrap.unitsName = new List<OptionWrap>();
        for(Product2 un : [SELECT Id, Name FROM Product2]){
            OptionWrap o = new OptionWrap();
            o.value = un.Name;
            o.label = un.Name;
            wrap.unitsName.add(o);
        }


        wrap.projects = new List<OptionWrap>();
        for(Project__c pr : [SELECT Id, Name FROM Project__c WHERE Active__c = true]){
            OptionWrap o = new OptionWrap();
            o.value = pr.Id;
            o.label = pr.Name;
            wrap.projects.add(o);
        }

        wrap.buildings = new List<OptionWrap>();
        for(Building__c b : [SELECT Id, Name FROM Building__c WHERE Active__c = true]){
            OptionWrap o = new OptionWrap();
            o.value = b.Id;
            o.label = b.Name;
            wrap.buildings.add(o);
        }

        wrap.unitStatus = new List<OptionWrap>();
        for(Schema.PicklistEntry ple : Product2.Unit_Status__c.getDescribe().getPicklistValues()){
            OptionWrap o = new OptionWrap();
            o.value = ple.getValue();
            o.label = ple.getLabel();
            wrap.unitStatus.add(o);
        }

        wrap.floors = new List<OptionWrap>();
        for(Schema.PicklistEntry ple : Product2.Floor__c.getDescribe().getPicklistValues()){
            OptionWrap o = new OptionWrap();
            o.value = ple.getValue();
            o.label = ple.getLabel();
            wrap.floors.add(o);
        }

        wrap.views = new List<OptionWrap>();
        for(Schema.PicklistEntry ple : Product2.View__c.getDescribe().getPicklistValues()){
            OptionWrap o = new OptionWrap();
            o.value = ple.getValue();
            o.label = ple.getLabel();
            wrap.views.add(o);
        }

        wrap.directions = new List<OptionWrap>();
        for(Schema.PicklistEntry ple : Product2.Direction__c.getDescribe().getPicklistValues()){
            OptionWrap o = new OptionWrap();
            o.value = ple.getValue();
            o.label = ple.getLabel();
            wrap.directions.add(o);
        }
        
        wrap.unitTypes = new List<OptionWrap>();
        for(Schema.PicklistEntry ple : Product2.Unit_Type__c.getDescribe().getPicklistValues()){
            OptionWrap o = new OptionWrap();
            o.value = ple.getValue();
            o.label = ple.getLabel();
            wrap.unitTypes.add(o);
        }
        
        wrap.option1 = new List<OptionWrap>();
        for(Schema.PicklistEntry ple : Product2.Option_1__c.getDescribe().getPicklistValues()){
            OptionWrap o = new OptionWrap();
            o.value = ple.getValue();
            o.label = ple.getLabel();
            wrap.option1.add(o);
        }
        
        wrap.option2 = new List<OptionWrap>();
        for(Schema.PicklistEntry ple : Product2.Option_2__c.getDescribe().getPicklistValues()){
            OptionWrap o = new OptionWrap();
            o.value = ple.getValue();
            o.label = ple.getLabel();
            wrap.option2.add(o);
        }
        

        wrap.propertyTypes = new List<OptionWrap>();
        for(Schema.RecordTypeInfo rt : Product2.SObjectType.getDescribe().getRecordTypeInfos()){
            if(rt.isAvailable() && !rt.isMaster()){
                OptionWrap o = new OptionWrap();
                o.value = rt.getRecordTypeId();
                o.label = rt.getName();
                wrap.propertyTypes.add(o);
            }
        }

        return wrap;
    }
    
   	public class OptionWrap {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
    }

    // Wrapper that holds all filter picklist values
    public class FilterOptionsWrapper {
        @AuraEnabled public List<OptionWrap> projects;
        @AuraEnabled public List<OptionWrap> buildings;
        @AuraEnabled public List<OptionWrap> unitStatus;
        @AuraEnabled public List<OptionWrap> floors;
        @AuraEnabled public List<OptionWrap> views;
        @AuraEnabled public List<OptionWrap> directions;
        @AuraEnabled public List<OptionWrap> propertyTypes;
        @AuraEnabled public List<OptionWrap> unitTypes;
        @AuraEnabled public List<OptionWrap> option1;
        @AuraEnabled public List<OptionWrap> option2;
        @AuraEnabled public List<OptionWrap> unitsName;
    }
  
}