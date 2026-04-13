/**
* @author : Rajat Rastogi
* @createdDate : 18-July-2025
* @Description : Apex class for Error Log insertion
*/
public class ErrorLogHelper {
	//creating logger record in the system
    public static Error_Log__c createLog(String className, String methodName, String message, String errorType, String logType, Decimal errorLineNo){
        Error_Log__c obj = new Error_Log__c();
        obj.Class_Name__c = className;
        obj.Method_Name__c = methodName;
        obj.Line_Number__c = errorLineNo;
        obj.Error_Type__c = errorType;
        obj.Error_Message__c = message;
        obj.Type__c = logType;
        return obj;
    }
    
    //creating logger record in the system
    public static Error_Log__c createLogWithRecord(list<string> recordIds, String className, String methodName, String message, String errorType, String logType, Decimal errorLineNo){
        Error_Log__c obj = new Error_Log__c();
        obj.Class_Name__c = className;
        obj.Method_Name__c = methodName;
        obj.Line_Number__c = errorLineNo;
        obj.Error_Type__c = errorType;
        obj.Error_Message__c = message;
        obj.Type__c = logType;
        if(recordIds != null){
            obj.RecordId_s__c = String.join(recordIds,',');
        }
        return obj;
    }
	
	//creating logger record in the system
    public static Error_Log__c createLogWithRecordIDSet(Set<Id> recordIds, String className, String methodName, String message, String errorType, String logType, Decimal errorLineNo){
        Error_Log__c obj = new Error_Log__c();
        obj.Class_Name__c = className;
        obj.Method_Name__c = methodName;
        obj.Line_Number__c = errorLineNo;
        obj.Error_Type__c = errorType;
        obj.Error_Message__c = message;
        obj.Type__c = logType;
        if(recordIds != null){
            obj.RecordId_s__c = String.join(recordIds,',');
        }
        return obj;
    }
        //creating logger record with record ids 
    //SC-87
    public static Error_Log__c prepareIntegrationLog(String logType,String input, String output, String statusCode, list<Id> recordIds, String className, String methodName,String errorMessage) {
        Error_Log__c log = new Error_Log__c();
        log.requestString__c = input;
        log.responseBody__c = output;
        log.Error_Message__c=errorMessage;
        log.Class_Name__c = className;
        log.Method_Name__c = methodName;
        if(recordIds != null){
            log.RecordId_s__c = String.join(recordIds,',');
        }
        log.Type__c = logType;
        //log.Type__c = IntegrationConstants.INTEGRATION_LOG_TYPE_SUCCESS;
        return log;
    }
    
    public static Error_Log__c createInfoLog(String className, String methodName,String recordIds, String message, String errorType, String logType){
        Error_Log__c obj = new Error_Log__c();
        obj.Class_Name__c = className;
        obj.Method_Name__c = methodName;
        obj.RecordId_s__c = recordIds;
        obj.Error_Type__c = errorType;
        obj.Error_Message__c = message;
        obj.Type__c = logType;
        return obj;
    }
}