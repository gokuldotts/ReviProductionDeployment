import { LightningElement, api, track, wire } from 'lwc';
import getDetails from '@salesforce/apex/DiscountController.getDetails';
import saveDiscount from '@salesforce/apex/DiscountController.saveDiscount';
import { CurrentPageReference } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getRecord } from 'lightning/uiRecordApi';
import USER_ID from '@salesforce/user/Id';
import { NavigationMixin } from 'lightning/navigation';
const FIELDS = ['User.Profile.Name'];

export default class DiscountClone extends NavigationMixin(LightningElement) {
    @api recordId;

    @track discount = {};
    @track installmentData = [];
    @track columns = [];
    showDiscountDetails = false;
    showPaymentPlanDetails = false;
    disabledResponseWithIn = false;
    disabledAgentComment = false;
    showFinalAgreedPrice = false;
    @track percentageError = false;
    objectName;
    opportunityName;
    unitName;
    basePrice;
    marketPrice;
    fixedAmount;
    totalAreaSQFT;
    markertPricePerSQFT;
    percentageDiscount;
    discountInSQFT;
    fixedAmountTotal = 0;
    percentageAmountTotal = 0;
    sqftAmountTotal = 0;
    managementTotalDiscount;
    balanceSpreadAvailable;
    finalAgreedPricet;
    unitAmount = 0;
    responseWithIn;
    salesAgentComment;
    salesAdminComment;
    customerRequestedDiscount = 0;
    customerRequestedDiscountPercentage = 0;
    customerRequestedDiscountSQFT = 0;
    profileName;
    showPaymentPlanMessage = false;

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

    @wire(getRecord, { recordId: USER_ID, fields: FIELDS })
    wiredUser({ error, data }) {
        if (data) {
            this.profileName = data.fields.Profile.value.fields.Name.value;
            console.log('this.profileName-->' + this.profileName);
            if (this.profileName == 'CRM Admin') {
                this.showPaymentPlanDetails = true;
                getDetails({ recordId: this.recordId })
                    .then((data) => {
                        console.log('data.finalAgreedPricet--->', data.finalAgreedPricet);
                        this.objectName = data.objectName;
                        if (data.objectName == 'Discount__c') {
                            this.unitAmount = data.finalAgreedPricet.toFixed(2);
                        }
                    })

            }
        } else if (error) {
            console.error(error);
        }
    }


    loadDetails() {
        getDetails({ recordId: this.recordId })
            .then((data) => {
                console.log('Data.paymentLineItems--->', data.paymentLineItems);
                this.objectName = data.objectName;
                if (data.objectName == 'Discount__c') {
                    this.installmentData = data.installments;
                    this.showDiscountDetails = true;
                    this.disabledResponseWithIn = true;
                    this.disabledAgentComment = true;
                }
                else {
                    if ((data?.paymentLineItems?.length || 0) === 0) {
                        console.log('Data.paymentLineItems --->', data?.paymentLineItems?.length || 0);
                        this.showPaymentPlanMessage = true;
                    }
                    else{
                    this.installmentData = data.paymentLineItems;
                    }
                }
                this.opportunityName = data.opportunityName;
                this.unitName = data.unitName;
                this.basePrice = data.basePrice;
                this.marketPrice = data.marketPrice;
                this.markertPricePerSQFT = data.markertPricePerSQFT;
                this.totalAreaSQFT = data.totalAreaSQFT;
                this.fixedAmount = data.fixedAmount;
                this.fixedAmountTotal = data.fixedAmountTotal || 0;
                this.percentageDiscount = data.percentageDiscount;
                this.percentageAmountTotal = data.percentageAmountTotal || 0;
                this.discountInSQFT = data.discountInSQFT;
                this.sqftAmountTotal = data.sqftAmountTotal || 0;
                this.customerRequestedDiscount = data.customerRequestedDiscount || 0;
                this.managementTotalDiscount = data.managementTotalDiscount;
                this.balanceSpreadAvailable = data.balanceSpreadAvailable;
                this.finalAgreedPricet = data.finalAgreedPricet;
                this.salesAdminComment = data.salesAdminComment;
                this.salesAgentComment = data.salesAgentComment;
                this.responseWithIn = data.responseWithIn;
                this.discount.Id = data.discountId;
                this.discount.Opportunity__c = data.opportunityId;
                this.discount.Unit__c = data.unitId;
                this.discount.Unit_Base_Price__c = data.basePrice;
                this.discount.Unit_Market_Price__c = data.marketPrice;
                this.discount.Fixed_Discount_Amount__c = data.fixedAmount;
                this.discount.Total_Fixed_Discount_Amount__c = data.fixedAmountTotal;
                this.discount.Percentage_Discount__c = data.percentageDiscount;
                this.discount.Total_Percentage_Discount__c = data.percentageAmountTotal;
                this.discount.Discount_in_Sq_ft_Amount__c = data.discountInSQFT;
                this.discount.Total_Discount_in_Sq_ft_Amount__c = data.sqftAmountTotal;
                this.discount.Market_Price_Per_SQFT__c = data.markertPricePerSQFT;
                this.discount.Total_Area_SQFT__c = data.totalAreaSQFT;
                this.discount.Customer_Requested_Discount__c = data.customerRequestedDiscount;
                this.discount.Management_Total_Discount__c = data.managementTotalDiscount;
                this.discount.Balance_spread_available__c = data.balanceSpreadAvailable;
                this.discount.Final_Agreed_Price__c = data.finalAgreedPricet;
                this.discount.Sales_Admin_Comments__c = data.salesAdminComment;
                this.discount.Sales_Agent_Comments__c = data.salesAgentComment;
                this.discount.Response_with_In__c = data.responseWithIn;

                this.calculateFinalAmount();
                this.setColumns();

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
        if (this.objectName === 'Discount__c') {
            cols.push(
                { label: 'Name', fieldName: 'Name' },
                { label: 'Due Date', fieldName: 'Due_Date__c', type: 'date', editable: true, typeAttributes: { year: "numeric", month: "2-digit", day: "2-digit", timeZone: "UTC" } },
                { label: 'Percentage (%)', fieldName: 'Percentage__c', type: 'number', editable: true },
                { label: 'Amount(AED)', fieldName: 'Amount__c', type: 'number' },
                { label: 'Delete/Remove', type: 'button-icon', typeAttributes: { iconName: 'utility:delete', name: 'delete', alternativeText: 'Delete', variant: 'bare' } }
            );
        }
        if (this.objectName != 'Discount__c') {
            cols.push(
                { label: 'Description', fieldName: 'Description__c', editable: true },
                { label: 'Days', fieldName: 'Days__c', type: 'number', editable: true },
                { label: 'Percentage (%)', fieldName: 'Percentage__c', type: 'number', editable: true },
                { label: 'Amount', fieldName: 'Amount__c', type: 'number' },
                { label: 'Delete/Remove', type: 'button-icon', typeAttributes: { iconName: 'utility:delete', name: 'delete', alternativeText: 'Delete', variant: 'bare' } }
            );
        }

        this.columns = cols;
    }
    handleDateTimeChange(event) {
        this.responseWithIn = event.detail.value;
        this.discount.Response_with_In__c = this.responseWithIn;
    }
    handleSalesAgentComment(event) {
        this.salesAgentComment = event.detail.value;
        this.discount.Sales_Agent_Comments__c = this.salesAgentComment;
    }
    handleSalesAdminComment(event) {
        this.salesAdminComment = event.detail.value;
        this.discount.Sales_Admin_Comments__c = this.salesAdminComment;
    }
    handleFixedAmountChange(event) {
    const val = event.detail ? event.detail.value : event.target.value;
    this.fixedAmount = val;
    this.fixedAmountTotal = val;
    this.discount.Fixed_Discount_Amount__c = val;
    this.discount.Total_Fixed_Discount_Amount__c = val;
    this.calculateAmount();
    this.calculateFinalAmount();
}

handlePercentageDiscountChange(event) {
    const val = event.detail ? event.detail.value : event.target.value;
    this.percentageDiscount = val;
    this.percentageAmountTotal = this.marketPrice * val / 100;
    this.discount.Percentage_Discount__c = val;
    this.discount.Total_Percentage_Discount__c = this.percentageAmountTotal;
    this.calculateAmount();
    this.calculateFinalAmount();
}

handleDiscountInSQFTChange(event) {
    const val = event.detail ? event.detail.value : event.target.value;
    this.discountInSQFT = val;
    this.sqftAmountTotal = this.totalAreaSQFT * val;
    this.discount.Discount_in_Sq_ft_Amount__c = val;
    this.discount.Total_Discount_in_Sq_ft_Amount__c = this.sqftAmountTotal;
    this.calculateAmount();
    this.calculateFinalAmount();
}
    calculateAmount() {
        if (this.objectName != 'Discount__c') {
            this.customerRequestedDiscount =
                Number(this.fixedAmountTotal || 0) +
                Number(this.percentageAmountTotal || 0) +
                Number(this.sqftAmountTotal || 0);
            console.log('this.customerRequestedDiscount-->', this.customerRequestedDiscount);
            console.log('this.marketPrice-->', this.marketPrice);
            this.customerRequestedDiscountPercentage = this.customerRequestedDiscount / this.marketPrice * 100;
            this.customerRequestedDiscountSQFT = this.customerRequestedDiscount / this.totalAreaSQFT;
            this.discount.Customer_Requested_Discount_Percentage__c = this.customerRequestedDiscountPercentage;
            this.discount.Customer_Requested_Discount_Per_sq_ft__c = this.customerRequestedDiscountSQFT;
            this.discount.Customer_Requested_Discount__c = this.customerRequestedDiscount;
        }
    }
    calculateFinalAmount() {
        console.log('this.customerRequestedDiscount-->', this.customerRequestedDiscount);
        console.log('this.discount.Customer_Requested_Discount__c-->', this.discount.Customer_Requested_Discount__c);
        this.managementTotalDiscount =
            Number(this.fixedAmountTotal || 0) +
            Number(this.percentageAmountTotal || 0) +
            Number(this.sqftAmountTotal || 0);
        this.balanceSpreadAvailable = Number(this.discount.Customer_Requested_Discount__c || 0) - Number(this.managementTotalDiscount || 0);
        this.finalAgreedPricet = this.marketPrice - this.managementTotalDiscount;
        this.discount.Management_Total_Discount__c = this.managementTotalDiscount;
        this.discount.Balance_spread_available__c = this.balanceSpreadAvailable;
        this.discount.Final_Agreed_Price__c = this.finalAgreedPricet;

    }
    handleNext() {
        this.showPaymentPlanDetails = true;

        if (this.objectName != 'Discount__c') {
            this.unitAmount = Number(
                Number(this.marketPrice || 0) - Number(this.customerRequestedDiscount || 0)
            ).toLocaleString(undefined, {
                minimumFractionDigits: 2,
                maximumFractionDigits: 2
            });
        }

        if (this.objectName == 'Discount__c') {
            this.unitAmount = Number(this.finalAgreedPricet).toLocaleString(undefined, {
                minimumFractionDigits: 2,
                maximumFractionDigits: 2
            });
            this.showFinalAgreedPrice = true;
        }

        this.sortedInstallments;
    }
    handlePrevious() {
        this.showPaymentPlanDetails = false;
    }
    get sortedInstallments() {
        let list = JSON.parse(JSON.stringify(this.installmentData));

        list.sort((a, b) => a.Sequence_Number__c - b.Sequence_Number__c);

        if (this.marketPrice && this.objectName != 'Discount__c') {
            list = list.map(row => ({
                ...row,
                Amount__c: Number(
                    (
                        ((Number(row.Percentage__c) || 0) / 100) *
                        (Number(this.marketPrice || 0) - Number(this.customerRequestedDiscount || 0))
                    ).toFixed(2)
                )

            }));
        }
        if (this.marketPrice && this.objectName == 'Discount__c') {
            list = list.map(row => ({
                ...row,
                Amount__c: Number(
                    (
                        ((Number(row.Percentage__c) || 0) / 100) * (Number(this.marketPrice || 0) - Number(this.managementTotalDiscount || 0))
                    ).toFixed(2)
                )

            }));
        }


        // Disable first and last installment
        if (list.length > 1) {
            list[0]._lock = true;                         // first
            list[list.length - 1]._lock = true;           // last
        }
        console.log('list-->', JSON.stringify(list));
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
        if (this.objectName != 'Discount__c') {
            const newInstall = {
                Id: Math.random().toString(36).substring(2),
                Description__c: '',
                Days__c: null,
                Percentage__c: 0,
                Amount__c: 0,
                Sequence_Number__c: insertPos + 1
            };
            list.splice(insertPos, 0, newInstall);

        }
        if (this.objectName == 'Discount__c') {
            const newInstall = {
                Id: Math.random().toString(36).substring(2),
                Name: insertPos + 'th Installment',
                Due_Date__c: null,
                Percentage__c: 0,
                Amount__c: 0,
                Sequence_Number__c: insertPos + 1
            };
            list.splice(insertPos, 0, newInstall);

        }



        // Resequence everything
        list = list.map((row, index) => ({
            ...row,
            //Sequence_Number__c: index + 1
             Sequence_Number__c: index
        }));

        this.installmentData = list;
        console.log('this.installmentDat-->', this.installmentData);
    }
    get mobileInstallments() {
    return this.sortedInstallments.map((row, index) => ({
        ...row,
        uiSequenceNumber: index + 1
    }));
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
            Sequence_Number__c: i + 1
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
        saveDiscount({ discount: this.discount, paymentLineItems: allInstallment })
            .then(result => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Discount record created successfully.',
                        variant: 'success'
                    })
                );
                this.dispatchEvent(new CloseActionScreenEvent());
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
    handleMobileDelete(event) {
        const rowId = event.currentTarget.dataset.rowId;
        const row = this.sortedInstallments.find(i => i.Id === rowId);
        if (!row) return;
        if (row._lock) {
            this.showToast("Error", "Reservation and Upon Handover cannot be deleted.", "error");
            return;
        }
        let list = this.sortedInstallments.filter(i => i.Id !== rowId);
        list = list.map((r, i) => ({ ...r, Sequence_Number__c: i + 1 }));
        this.installmentData = list;
    }

    // Fix 2: Mobile field edit handler — reads data-id and data-field from input
    handleMobileFieldChange(event) {
        const rowId = event.currentTarget.dataset.id;
        const field = event.currentTarget.dataset.field;
        const val = event.target.value;
        this.installmentData = this.installmentData.map(row => {
            if (row.Id === rowId) {
                return { ...row, [field]: val };
            }
            return row;
        });
        this.installmentData = [...this.sortedInstallments];
        this.percentageError = this.totalPercentage !== 100;
    }

    handleCancel() {
        try {
            this.dispatchEvent(new CloseActionScreenEvent());
        } catch(e) {}
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.recordId,
                actionName: 'view'
            }
        });
    }
    get isMobile() {
        return window.innerWidth < 768;
    }

    get isDesktop() {
        return window.innerWidth >= 768;
    }
    get isDiscountObject() {
        return this.objectName === 'Discount__c';
    }
}