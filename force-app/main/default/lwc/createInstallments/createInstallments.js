import { LightningElement, api, track, wire } from 'lwc';
import getDetails from '@salesforce/apex/CreateInstallmentController.getDetails';
import saveDiscount from '@salesforce/apex/CreateInstallmentController.saveDiscount';
import { CurrentPageReference } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getRecord } from 'lightning/uiRecordApi';
import USER_ID from '@salesforce/user/Id';
const FIELDS = ['User.Profile.Name'];

export default class CreateInstallments extends LightningElement {
    @api recordId;

    @track installmentData = [];
    @track columns = [];
    @track percentageError = false;
    @track showMessage = false;
    totalunitPrice;

    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        console.log('this.recordId-->', this.recordId);
        if (this.recordId != undefined) {
        }
        else {
            if (currentPageReference) {
                this.recordId = currentPageReference.state.recordId;
            }
        }

    }

    connectedCallback() {
        this.loadDetails();
    }



    loadDetails() {
        getDetails({ recordId: this.recordId })
            .then((data) => {
                if(data.paymentLineItems){
                this.installmentData = data.paymentLineItems;
                this.totalunitPrice = data.totalunitPrice;
                this.setColumns();
                this.sortedInstallments;
                }
                else{
                 this.showMessage = true;
                }

            })
            .catch((error) => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error',
                        message: error.body ? error.body.message : error.message,
                        variant: 'error'
                    })
                );
            });
    }
    setColumns() {
        let cols = [];
            cols.push(
                { label: 'Description', fieldName: 'Description__c', editable: true },
                { label: 'Days', fieldName: 'Days__c', type: 'number', editable: true },
                { label: 'Percentage (%)', fieldName: 'Percentage__c', type: 'number', editable: true },
                { label: 'Amount', fieldName: 'Amount__c', type: 'number' },
                { label: 'Delete/Remove', type: 'button-icon', typeAttributes: { iconName: 'utility:delete', name: 'delete', alternativeText: 'Delete', variant: 'bare' } }
            );

        this.columns = cols;
    }


    get sortedInstallments() {
        let list = JSON.parse(JSON.stringify(this.installmentData));

        list.sort((a, b) => a.Sequence_Number__c - b.Sequence_Number__c);

        if (this.totalunitPrice) {
            list = list.map(row => ({
                ...row,
                Amount__c: Number(
                    (
                        ((Number(row.Percentage__c) || 0) / 100) * (Number(this.totalunitPrice || 0))
                    ).toFixed(2)
                )

            }));
        }

        // Disable first and last installment
        if (list.length > 1) {
            list[0]._lock = true;                         // first
            list[list.length - 1]._lock = true;           // last
        }
        console.log('list-->', list);
        return list;
    }

    /** Total percentage calculation */
    get totalPercentage() {
        return this.installmentData.reduce(
            (sum, row) => sum + Number(row.Percentage__c || 0),
            0
        );
    }

    /** Handle new installment add BEFORE last */
    handleAdd() {
        let list = [...this.sortedInstallments];

        const last = list[list.length - 1];
        const insertPos = list.length - 1;  // before last
            const newInstall = {
                Id: Math.random().toString(36).substring(2),
                Description__c: '',
                Days__c: null,
                Percentage__c: 0,
                Amount__c: 0,
                Sequence_Number__c: insertPos + 1
            };
            list.splice(insertPos, 0, newInstall);

        // Resequence everything
        list = list.map((row, index) => ({
            ...row,
            //Sequence_Number__c: index + 1
            Sequence_Number__c: index
        }));

        this.installmentData = list;
        console.log('this.installmentDat-->', this.installmentData);
    }

    /** Edit handling */
    handleCellChange(event) {
        const updates = event.detail.draftValues;

        updates.forEach(update => {
            this.installmentData = this.installmentData.map(row => {
                if (row.Id === update.Id) {
                    return { ...row, ...update };
                }
                return row;
            });
        });

        // IMPORTANT: Force reactivity
        this.installmentData = [...this.sortedInstallments];

        // clear draft values from the datatable
        this.template.querySelector('lightning-datatable').draftValues = [];

        this.percentageError = this.totalPercentage !== 100;
    }

    /** Delete only middle installments */
    handleRowAction(event) {
        const row = event.detail.row;
        if (row._lock) {
            this.showToast("Error", "Reservation and Upon Handover cannot be deleted.", "error");
            return;
        }
        let list = this.sortedInstallments.filter(i => i.Id !== row.Id);

        // Resequence after delete
        list = list.map((row, i) => ({
            ...row,
            //Sequence_Number__c: i + 1
            Sequence_Number__c: i

        }));
        this.installmentData = list;
        console.log('this.installmentDat-->', this.installmentData);
    }

    /** Toast utility */
    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({ title, message, variant })
        );
    }
    handleSaveDetails() {
        let allInstallment = [...this.sortedInstallments];
        console.log('allInstallment->', allInstallment);
        if (this.totalPercentage !== 100) {
            this.showToast("Error", "Percentage Must be 100%.", "error");
            return;
        }
        for (let inst of allInstallment) {

            // Description Check
            if ((!inst.Description__c || inst.Description__c.trim() === "") && this.objectName != 'Discount__c') {
                this.showToast("Error", "Description cannot be blank.", "error");
                return;
            }

            // Days Check
            if ((inst.Days__c === null || inst.Days__c === "" || Number(inst.Days__c) < 0) && this.objectName != 'Discount__c') {
                this.showToast("Error", "Days cannot be blank or negative.", "error");
                return;
            }
            // Percentage Check
            if (inst.Percentage__c === null || inst.Percentage__c === "" || Number(inst.Percentage__c) <= 0) {
                this.showToast("Error", "Percentage must be greater than 0.", "error");
                return;
            }
            if ((inst.Due_Date__c === null || inst.Due_Date__c === "") && this.objectName == 'Discount__c') {
                this.showToast("Error", "Due Date cannot be blank.", "error");
                return;
            }

        }
        saveDiscount({ oppId: this.recordId, paymentLineItems: allInstallment })
            .then(result => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Discount record created successfully.',
                        variant: 'success'
                    })
                );
                this.dispatchEvent(new CloseActionScreenEvent());
            })
            .catch(error => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error creating Discount',
                        message: error.body ? error.body.message : error.message,
                        variant: 'error'
                    })
                );
            });
    }
}