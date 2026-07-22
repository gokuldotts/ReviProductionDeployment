public with sharing class PaymentPlanApprovalController {

    @AuraEnabled(cacheable=true)
    public static List<ApprovalDataWrapper> getApprovalData(Id opportunityId) {

        List<Payment_Plan_Approval__c> approvals = [
            SELECT Id, Unit__r.Name, unit__r.Unit_Status__c,Payment_Plan__r.Name, Approval_Status__c
            FROM Payment_Plan_Approval__c
            WHERE Opportunity__c = :opportunityId
        ];
        system.debug('approvals'+approvals);
        Map<Id, String> approvalComments = new Map<Id, String>();

        for (ProcessInstanceStep step : [
            SELECT ProcessInstance.TargetObjectId, Comments,StepStatus
            FROM ProcessInstanceStep
            WHERE ProcessInstance.TargetObjectId IN :approvals and (StepStatus ='Approved' or StepStatus ='Rejected')
        ]) {
            system.debug('step.Comments'+step.Comments);
            approvalComments.put(step.ProcessInstance.TargetObjectId, step.Comments);
            system.debug('approvalComments'+approvalComments);
        }

        List<ApprovalDataWrapper> result = new List<ApprovalDataWrapper>();

        for (Payment_Plan_Approval__c rec : approvals) {
            ApprovalDataWrapper wrap = new ApprovalDataWrapper();
            wrap.id = rec.Unit__c;
            wrap.unitName = rec.Unit__r.Name;
            wrap.unitStatus = rec.unit__r.Unit_Status__c;
            wrap.paymentPlan = rec.Payment_Plan__r.Name;
            wrap.status = rec.Approval_Status__c;
            wrap.comment = approvalComments.get(rec.Id);

            result.add(wrap);
        }

        return result;
    }

    public class ApprovalDataWrapper {
         @AuraEnabled public String id;
        @AuraEnabled public String unitName;
         @AuraEnabled public String unitStatus;
        @AuraEnabled public String paymentPlan;
        @AuraEnabled public String status;
        @AuraEnabled public String comment;
    }
}