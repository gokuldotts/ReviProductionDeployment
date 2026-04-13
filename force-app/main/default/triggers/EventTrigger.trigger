trigger EventTrigger on Event (after Insert, after update, after delete, before Insert, before update, before delete) {
      if (Revi_Utility.ignoreEventTrigger == false) {
        TriggerFactory.createHandler(Event.sObjectType);
    }
}