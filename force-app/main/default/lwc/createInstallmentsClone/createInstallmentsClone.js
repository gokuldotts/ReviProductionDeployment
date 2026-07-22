import { LightningElement, api, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getDetails from '@salesforce/apex/CreateInstallmentController.getDetails';
import saveDiscount from '@salesforce/apex/CreateInstallmentController.saveDiscount';
import { CurrentPageReference } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import formFactor from '@salesforce/client/formFactor';

export default class CreateInstallmentsClone extends NavigationMixin(LightningElement) {
    @api recordId;

    @track installmentData = [];
    @track columns = [];
    @track percentageError = false;
    @track showMessage = false;
    totalunitPrice;

    get isMobile() {
        return formFactor === 'Small' || window.innerWidth <= 768;
    }

    // ─── Page Reference (Quick Action support) ───────────────────────────────────
    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        if (!this.recordId && currentPageReference) {
            this.recordId = currentPageReference.state.recordId;
        }
    }

    // ─── Lifecycle ───────────────────────────────────────────────────────────────
    connectedCallback() {
        this.loadDetails();
    }

    // ─── Data Loading ────────────────────────────────────────────────────────────
    loadDetails() {
        getDetails({ recordId: this.recordId })
            .then((data) => {
                if (data.paymentLineItems) {
                    this.installmentData = data.paymentLineItems;
                    this.totalunitPrice = data.totalunitPrice;
                    this.setColumns();
                } else {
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

    // ─── Datatable columns (desktop only) ────────────────────────────────────────
    setColumns() {
        this.columns = [
            { label: 'Description',    fieldName: 'Description__c', editable: true },
            { label: 'Days',           fieldName: 'Days__c',         type: 'number', editable: true },
            { label: 'Percentage (%)', fieldName: 'Percentage__c',   type: 'number', editable: true },
           // { label: 'Amount',         fieldName: 'Amount__c',       type: 'number' },
           { 
            label: 'Amount',
            fieldName: 'Amount__c',
            type: 'currency',
            typeAttributes: {
                currencyCode: 'AED',
                minimumFractionDigits: 2,
                maximumFractionDigits: 2
            }
        },
            {
                label: 'Delete/Remove',
                type: 'button-icon',
                typeAttributes: {
                    iconName: 'utility:delete',
                    name: 'delete',
                    alternativeText: 'Delete',
                    variant: 'bare'
                }
            }
        ];
    }
    get sortedInstallments() {
    let list = JSON.parse(JSON.stringify(this.installmentData));
    list.sort((a, b) => a.Sequence_Number__c - b.Sequence_Number__c);

    list = list.map(row => {
        const amount = Number(
            (((Number(row.Percentage__c) || 0) / 100) * Number(this.totalunitPrice || 0)).toFixed(2)
        );

        return {
            ...row,
            Amount__c: amount,
            formattedAmount: amount.toLocaleString('en-US', {
                minimumFractionDigits: 2,
                maximumFractionDigits: 2
            })
        };
    });

    if (list.length > 1) {
        list[0]._lock = true;
        list[list.length - 1]._lock = true;
    }

    return list;
}

    // ─── Computed: total percentage ───────────────────────────────────────────────
    get totalPercentage() {
        return this.installmentData.reduce(
            (sum, row) => sum + Number(row.Percentage__c || 0),
            0
        );
    }

    // ─── Add Installment (inserts before last row) ────────────────────────────────
    handleAdd() {
        let list = [...this.sortedInstallments];
        const insertPos = list.length - 1;

        const newInstall = {
            Id: Math.random().toString(36).substring(2),
            Description__c: '',
            Days__c: null,
            Percentage__c: 0,
            Amount__c: 0,
            Sequence_Number__c: insertPos
        };
        list.splice(insertPos, 0, newInstall);
        list = list.map((row, index) => ({ ...row, Sequence_Number__c: index }));
        this.installmentData = list;
    }

    // ─── Desktop: inline datatable cell edit ─────────────────────────────────────
    handleCellChange(event) {
        const updates = event.detail.draftValues;

        updates.forEach(update => {
            this.installmentData = this.installmentData.map(row =>
                row.Id === update.Id ? { ...row, ...update } : row
            );
        });

        this.installmentData = [...this.sortedInstallments];
        this.template.querySelector('lightning-datatable').draftValues = [];
        this.percentageError = this.totalPercentage !== 100;
    }

    // ─── Desktop: row delete action ───────────────────────────────────────────────
    handleRowAction(event) {
        const row = event.detail.row;
        if (row._lock) {
            this.showToast('Error', 'Reservation and Upon Handover cannot be deleted.', 'error');
            return;
        }
        let list = this.sortedInstallments.filter(i => i.Id !== row.Id);
        list = list.map((r, i) => ({ ...r, Sequence_Number__c: i }));
        this.installmentData = list;
    }

    // ─── Mobile: field change ─────────────────────────────────────────────────────
    handleMobileFieldChange(event) {
        const id    = event.target.dataset.id;
        const field = event.target.dataset.field;
        const value = event.target.value;

        this.installmentData = this.installmentData.map(row => {
            if (row.Id === id) {
                return { ...row, [field]: field === 'Description__c' ? value : Number(value) };
            }
            return row;
        });

        this.installmentData = [...this.sortedInstallments];
        this.percentageError = this.totalPercentage !== 100;
    }

    // ─── Mobile: delete card ──────────────────────────────────────────────────────
    handleMobileDelete(event) {
        const id  = event.currentTarget.dataset.id;
        const row = this.sortedInstallments.find(r => r.Id === id);

        if (row && row._lock) {
            this.showToast('Error', 'Reservation and Upon Handover cannot be deleted.', 'error');
            return;
        }

        let list = this.sortedInstallments.filter(r => r.Id !== id);
        list = list.map((r, i) => ({ ...r, Sequence_Number__c: i }));
        this.installmentData = list;
    }

    // ─── Cancel: close modal, go back to record ───────────────────────────────────
    handleCancel() {
        // Close the Quick Action / Screen Action modal
        this.dispatchEvent(new CloseActionScreenEvent());

        // Navigate to the record detail page
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.recordId,
                actionName: 'view'
            }
        });
    }

    // ─── Save ─────────────────────────────────────────────────────────────────────
    handleSaveDetails() {
        const allInstallment = [...this.sortedInstallments];

        if (this.totalPercentage !== 100) {
            this.showToast('Error', 'Percentage Must be 100%.', 'error');
            return;
        }

        for (let inst of allInstallment) {
            if ((!inst.Description__c || inst.Description__c.trim() === '') && this.objectName !== 'Discount__c') {
                this.showToast('Error', 'Description cannot be blank.', 'error');
                return;
            }
            if ((inst.Days__c === null || inst.Days__c === '' || Number(inst.Days__c) < 0) && this.objectName !== 'Discount__c') {
                this.showToast('Error', 'Days cannot be blank or negative.', 'error');
                return;
            }
            if (inst.Percentage__c === null || inst.Percentage__c === '' || Number(inst.Percentage__c) <= 0) {
                this.showToast('Error', 'Percentage must be greater than 0.', 'error');
                return;
            }
            if ((inst.Due_Date__c === null || inst.Due_Date__c === '') && this.objectName === 'Discount__c') {
                this.showToast('Error', 'Due Date cannot be blank.', 'error');
                return;
            }
        }

        saveDiscount({ oppId: this.recordId, paymentLineItems: allInstallment })
            .then(() => {
                // 1. Show success toast
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Installments created successfully.',
                        variant: 'success'
                    })
                );

                // 2. Close the Quick Action / Screen Action modal
                this.dispatchEvent(new CloseActionScreenEvent());

                // 3. Navigate to record detail page (refreshes the record view)
                this[NavigationMixin.Navigate]({
                    type: 'standard__recordPage',
                    attributes: {
                        recordId: this.recordId,
                        actionName: 'view'
                    }
                });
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

    // ─── Toast utility ────────────────────────────────────────────────────────────
    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}