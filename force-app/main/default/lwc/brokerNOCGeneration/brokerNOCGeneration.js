import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import sendBrokerNOC from '@salesforce/apex/BrokerNOCService.sendBrokerNOC';

export default class BrokerNOCGeneration extends LightningElement {
    @api recordId;

    async handleSendNOC() {
        try {
            await sendBrokerNOC({ brokerId: this.recordId });

            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Success',
                    message: 'Broker NOC sent successfully!',
                    variant: 'success'
                })
            );

            // ✅ Close the Quick Action modal
            this.dispatchEvent(new CloseActionScreenEvent());


        } catch(error) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: error.body.message,
                    variant: 'error'
                })
            );
        }
    }
    handleGenerateNOC() {
    window.open(`/apex/BrokerNOC?id=${this.recordId}`, '_blank');
    this.dispatchEvent(new CloseActionScreenEvent());

}

}