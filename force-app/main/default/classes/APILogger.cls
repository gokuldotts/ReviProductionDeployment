/**
 * @description        Utility class used for logging API callout details
 *                     into API_Log__c custom object.
 *                     Supports success and failure scenarios and
 *                     performs bulk insertion of logs.
 *
 * @last modified on   2026-03-04
 */
public with sharing class APILogger {
	private static List<API_Log__c> logsToInsert = new List<API_Log__c>();

	/**
	 * @description Logs API callout request, response, and exception details.
	 *              This method prepares the API_Log__c record but does not
	 *              immediately insert into database.
	 *
	 * @param requestData   The request payload or endpoint URL used in callout
	 * @param response      The HttpResponse object returned from callout (if successful)
	 * @param ex            Exception object if any error occurred during callout
	 * @param className     Name of the Apex class making the callout
	 * @param methodName    Name of the method making the callout
	 */
	public static void logCallout(
		String requestData,
		HttpResponse response,
		Exception ex,
		String className,
		String methodName
	) {
		API_Log__c log = new API_Log__c();
		log.Request_Data__c = requestData;
		log.Class_Name__c = className;
		log.Method_Name__c = methodName;

		if (response != null) {
			log.Response_Code__c = String.valueOf(response.getStatusCode());
			log.Response_Data__c = response.getBody();

			if (
				response.getStatusCode() >= 200 &&
				response.getStatusCode() < 300
			) {
				log.Status__c = 'Success';
			} else {
				log.Status__c = 'Failure';
				log.Failure_Reason__c =
					'HTTP Error: ' +
					response.getStatusCode() +
					' - ' +
					response.getBody();
			}
		} else if (ex != null) {
			log.Status__c = 'Failure';
			log.Failure_Reason__c = ex.getMessage();
		}

		logsToInsert.add(log);
	}

	/**
	 * @description Inserts all accumulated API logs into the database
	 *              using partial success (allOrNone = false).
	 *              Clears the list after insertion.
	 */
	public static void insertLogs() {
		if (!logsToInsert.isEmpty()) {
			Database.insert(logsToInsert, false);
			logsToInsert.clear();
		}
	}
}