/**
 * Handler for BrokerAgreementNOCTrigger.
 *
 * Maintains Tagged_NOC_Count__c on Product2 by counting how many
 * Broker_Agreement_NOC__c records reference the product via
 * Unit_1_del__c or Unit_2_del__c.
 *
 * Strategy: recalculate from DB so counts are always accurate,
 * even in bulk or recursive scenarios.
 *
 * NOTE: Product2.Tagged_NOC_Count__c has precision=1 (max value 9).
 * If business volumes require counts >9 the field precision must be increased.
 */
public with sharing class BrokerAgreementNOCTriggerHandler {

    // ─── called directly from trigger (no logic in trigger body) ──────────

    public void run() {
        if (!Trigger.isAfter) {
            return;
        }
        List<Broker_Agreement_NOC__c> newList    = (List<Broker_Agreement_NOC__c>) Trigger.new;
        List<Broker_Agreement_NOC__c> oldList    = (List<Broker_Agreement_NOC__c>) Trigger.old;
        Map<Id, Broker_Agreement_NOC__c> oldMap  = (Map<Id, Broker_Agreement_NOC__c>) Trigger.oldMap;

        if (Trigger.isInsert || Trigger.isUndelete) {
            onAfterInsert(newList);
        } else if (Trigger.isUpdate) {
            onAfterUpdate(newList, oldMap);
        } else if (Trigger.isDelete) {
            onAfterDelete(oldList);
        }
    }

    // ─── public entry points ───────────────────────────────────────────────

    @TestVisible
    public void onAfterInsert(List<Broker_Agreement_NOC__c> newList) {
        recalculateNOCCounts(collectProductIds(newList));
    }

    @TestVisible
    public void onAfterUpdate(
        List<Broker_Agreement_NOC__c> newList,
        Map<Id, Broker_Agreement_NOC__c> oldMap
    ) {
        Set<Id> productIds = new Set<Id>();
        for (Broker_Agreement_NOC__c noc : newList) {
            Broker_Agreement_NOC__c oldNoc = oldMap.get(noc.Id);
            // New values
            if (noc.Unit_1_del__c != null) {
                productIds.add(noc.Unit_1_del__c);
            }
            if (noc.Unit_2_del__c != null) {
                productIds.add(noc.Unit_2_del__c);
            }
            // Old values — needed to decrement products that were removed or changed
            if (oldNoc.Unit_1_del__c != null) {
                productIds.add(oldNoc.Unit_1_del__c);
            }
            if (oldNoc.Unit_2_del__c != null) {
                productIds.add(oldNoc.Unit_2_del__c);
            }
        }
        recalculateNOCCounts(productIds);
    }

    @TestVisible
    public void onAfterDelete(List<Broker_Agreement_NOC__c> oldList) {
        recalculateNOCCounts(collectProductIds(oldList));
    }

    // ─── private helpers ────────────────────────────────────────────────────

    private Set<Id> collectProductIds(List<Broker_Agreement_NOC__c> records) {
        Set<Id> productIds = new Set<Id>();
        for (Broker_Agreement_NOC__c noc : records) {
            if (noc.Unit_1_del__c != null) {
                productIds.add(noc.Unit_1_del__c);
            }
            if (noc.Unit_2_del__c != null) {
                productIds.add(noc.Unit_2_del__c);
            }
        }
        return productIds;
    }

    /**
     * Re-queries the live count for every affected Product2 and performs a
     * single DML update.  The two aggregate queries cover Unit_1 and Unit_2
     * independently; their results are summed in a map before writing.
     */
    @TestVisible
    private void recalculateNOCCounts(Set<Id> productIds) {
        if (productIds.isEmpty()) {
            return;
        }

        if (!Schema.sObjectType.Broker_Agreement_NOC__c.isAccessible()) {
            throw new System.NoAccessException();
        }

        Map<Id, Integer> countMap = new Map<Id, Integer>();
        for (Id pid : productIds) {
            countMap.put(pid, 0);
        }

        for (AggregateResult ar : [
            SELECT Unit_1_del__c prodId, COUNT(Id) cnt
            FROM Broker_Agreement_NOC__c
            WHERE Unit_1_del__c IN :productIds
            GROUP BY Unit_1_del__c
        ]) {
            Id pid = (Id) ar.get('prodId');
            countMap.put(pid, countMap.get(pid) + (Integer) ar.get('cnt'));
        }

        for (AggregateResult ar : [
            SELECT Unit_2_del__c prodId, COUNT(Id) cnt
            FROM Broker_Agreement_NOC__c
            WHERE Unit_2_del__c IN :productIds
            GROUP BY Unit_2_del__c
        ]) {
            Id pid = (Id) ar.get('prodId');
            countMap.put(pid, countMap.get(pid) + (Integer) ar.get('cnt'));
        }

        List<Product2> toUpdate = new List<Product2>();
        for (Id pid : countMap.keySet()) {
            toUpdate.add(new Product2(
                Id = pid,
                Tagged_NOC_Count__c = countMap.get(pid)
            ));
        }

        if (!toUpdate.isEmpty()) {
            if (!Schema.sObjectType.Product2.isUpdateable()) {
                throw new System.NoAccessException();
            }
            update toUpdate;
        }
    }
}