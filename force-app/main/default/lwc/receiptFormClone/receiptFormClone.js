import { LightningElement, api, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import { getPicklistValues, getObjectInfo } from 'lightning/uiObjectInfoApi';
import RECEIPT_OBJECT from '@salesforce/schema/Receipt__c';
import PAYMENT_TYPE from '@salesforce/schema/Receipt__c.Payment_Type__c';
import RECEIPT_TYPE from '@salesforce/schema/Receipt__c.Receipt_Type__c';
import TYPE from '@salesforce/schema/Receipt__c.Type__c';
import { createRecord, getRecord } from 'lightning/uiRecordApi';
import sendReceiptToCustomer from '@salesforce/apex/ReceiptFormControllerClone.sendReceiptToCustomer';
import getReceiptPDFUrl from '@salesforce/apex/ReceiptFormControllerClone.getReceiptPDFUrl';
import createPaymentReceipt from '@salesforce/apex/ReceiptFormControllerClone.createPaymentReceipt';
import getCharges from '@salesforce/apex/ReceiptFormControllerClone.getCharges';
import getActiveUsers from '@salesforce/apex/ReceiptFormControllerClone.getActiveUsers';
import sendReceiptToInternalUsers from '@salesforce/apex/ReceiptFormControllerClone.sendReceiptToInternalUsers';
import NAME_FIELD from '@salesforce/schema/Opportunity.Name';
import TOTAL_PAID_AMOUNT from '@salesforce/schema/Opportunity.Total_Paid_Amount__c';
import BOOKING_AMOUNT from '@salesforce/schema/Opportunity.Booking_Amount__c';
import RESERVATION_AMOUNT from '@salesforce/schema/Opportunity.Reservation_Amount__c';
import TOTAL_CHARHES from '@salesforce/schema/Opportunity.Total_Charges__c';
import TOTAL_REFUND_AMOUNT from '@salesforce/schema/Opportunity.Total_Refund_Amount__c';
import TOTAL_UNIT_PRICE from '@salesforce/schema/Opportunity.Total_Unit_Price__c';
import TOTAL_REMAINING_AMOUNT from '@salesforce/schema/Opportunity.Total_Remaining_Amount__c';
import IS_BOOKING_PAID from '@salesforce/schema/Opportunity.Is_Booking_Amount_Paid__c';
import IS_RESERVATION_PAID from '@salesforce/schema/Opportunity.Is_Reservation_Amount_Paid__c';
import USER_ID from '@salesforce/user/Id';
import PROFILE_NAME_FIELD from '@salesforce/schema/User.Profile.Name';
import FORM_FACTOR from '@salesforce/client/formFactor'; // 'Small' | 'Medium' | 'Large'

const oppFields = [
    NAME_FIELD,
    TOTAL_PAID_AMOUNT,
    BOOKING_AMOUNT,
    RESERVATION_AMOUNT,
    TOTAL_CHARHES,
    TOTAL_REFUND_AMOUNT,
    TOTAL_UNIT_PRICE,
    TOTAL_REMAINING_AMOUNT,
    IS_BOOKING_PAID,
    IS_RESERVATION_PAID
];

export default class ReceiptForm extends NavigationMixin(LightningElement) {

    // Add these tracked properties at the top with your others
    @api recordId;
    @track showReceipt = false;
    @track showReceiptForm = true;
    @track showReceiptType = false;
    @track showRefundTable = false;
    @track isAmountDisabled = false;
    @track opportunity;
    receiptId;

    @track amount;
    @track paymentDate;
    @track paymentType;
    @track type;
    @track selectedReceiptType;
    @track chequeNumber;
    @track bankReferenceNumber;
    showChequeNumber = false;
    showBankReferenceNumber = false;
    isUserModalOpen = false;
    userData = [];
    selectedUsers = [];
    isUserLoading = false;
    @track pdfUrl;         // used by desktop iframe
    @track pdfDownloadUrl;

    // Picklist options
    @track paymentTypeOptions = [];
    @track receiptTypeOptions = [];
    @track typeOptions = [];
    @track charges = [];
    @track showCharges = false;
    @track profileName;
    @track hideSendButton = false;

    userColumns = [
        { label: 'Name', fieldName: 'Name' },
        { label: 'Email', fieldName: 'Email' },
        { label: 'Phone', fieldName: 'Phone' },
        { label: 'Profile', fieldName: 'profileName' }
    ];

    // ── Mobile detection ──────────────────────────────────────────────────────
    get isMobile() {
        return FORM_FACTOR === 'Small';
    }

    get isDesktop() {
        return !this.isMobile;
    }
    // ─────────────────────────────────────────────────────────────────────────

    @wire(getRecord, {
        recordId: USER_ID,
        fields: [PROFILE_NAME_FIELD]
    })
    wiredUser({ error, data }) {
        if (data) {
            this.profileName = data.fields.Profile.displayValue || data.fields.Profile.value.fields.Name.value;
            console.log('Profile Name:', this.profileName);
            this.hideSendButton = this.profileName === 'Finance Manager';
        } else if (error) {
            console.error('Error fetching profile name', error);
        }
    }

    // Load Object Info
    @wire(getObjectInfo, { objectApiName: RECEIPT_OBJECT }) objectInfo;

    // Fetch Payment_Type__c values
    @wire(getPicklistValues, {
        recordTypeId: '$objectInfo.data.defaultRecordTypeId',
        fieldApiName: PAYMENT_TYPE
    })
    wiredPaymentTypeValues({ data, error }) {
        if (data) {
            this.paymentTypeOptions = data.values;
        } else if (error) {
            console.error(error);
        }
    }

    // Fetch Receipt_Type__c values
    @wire(getPicklistValues, {
        recordTypeId: '$objectInfo.data.defaultRecordTypeId',
        fieldApiName: RECEIPT_TYPE
    })
    wiredReceiptTypeValues({ data, error }) {
        if (data) {
            this.receiptTypeOptions = data.values;
        } else if (error) {
            console.error(error);
        }
    }

    // Fetch Type__c values
    @wire(getPicklistValues, {
        recordTypeId: '$objectInfo.data.defaultRecordTypeId',
        fieldApiName: TYPE
    })
    wiredTypeValues({ data, error }) {
        if (data) {
            this.typeOptions = data.values;
        } else if (error) {
            console.error(error);
        }
    }

    @wire(getRecord, { recordId: '$recordId', fields: oppFields })
    wiredRecord({ error, data }) {
        if (data) {
            this.opportunity = {
                Id: data.id,
                Name: data.fields.Name.value,
                TotalPaidAmount: new Intl.NumberFormat('en-IN').format(data.fields.Total_Paid_Amount__c.value || 0),
                BookingAmount: data.fields.Booking_Amount__c.value,
                ReservationAmount: data.fields.Reservation_Amount__c.value,
                TotalCharge: new Intl.NumberFormat('en-IN').format(data.fields.Total_Charges__c.value || 0),
                TotalRefundAmount: data.fields.Total_Refund_Amount__c.value,
                TotalUnitPrice: new Intl.NumberFormat('en-IN').format(data.fields.Total_Unit_Price__c.value || 0),
                TotalRemainingAmount: new Intl.NumberFormat('en-IN').format(data.fields.Total_Remaining_Amount__c.value || 0),
                IsBookingAmountPaid: data.fields.Is_Booking_Amount_Paid__c.value,
                IsReservationAmountPaid: data.fields.Is_Reservation_Amount_Paid__c.value
            };
            let totalPaid = this.opportunity.TotalPaidAmount || 0;
            let booking = this.opportunity.BookingAmount || 0;
            let reservation = this.opportunity.ReservationAmount || 0;
            let refunded = this.opportunity.TotalRefundAmount || 0;

            let amountDue = 0;

            if (this.opportunity.Is_Booking_Refundable && this.opportunity.Is_Reservation_Refundable) {
                amountDue = Math.abs(totalPaid - refunded);
            }
            else if (this.opportunity.Is_Booking_Refundable) {
                amountDue = Math.abs(totalPaid - refunded - reservation);
            }
            else if (this.opportunity.Is_Reservation_Refundable) {
                amountDue = Math.abs(totalPaid - booking - refunded);
            }
            else {
                amountDue = totalPaid == 0 ? 0 : Math.abs(totalPaid - booking - reservation - refunded);
            }

            this.opportunity.AmountDueToRefund = amountDue.toFixed(2);

        } else if (error) {
            console.error('Error fetching record', error);
        }
    }

    handleChange(event) {
        const field = event.target.dataset.field;
        const value = event.target.value;
        if (field === 'Receipt_Type__c') {
            this.selectedReceiptType = value;
            if (value === 'Refund') {
                this.showRefundTable = false;
            } else {
                this.showRefundTable = false;
            }
        } else if (field === 'Amount__c') {
            this.amount = value;
        } else if (field === 'Payment_Date__c') {
            this.paymentDate = value;
        } else if (field === 'Payment_Type__c') {
            this.paymentType = value;
            console.log('this.paymentType', this.paymentType);
            if (this.paymentType === 'Cheque') {
                this.bankReferenceNumber = '';
                this.showBankReferenceNumber = false;
                this.showChequeNumber = true;
            }
            else if (this.paymentType === 'Net Banking') {
                this.chequeNumber = '';
                this.showBankReferenceNumber = true;
                this.showChequeNumber = false;
            } else {
                this.bankReferenceNumber = '';
                this.chequeNumber = '';
                this.showChequeNumber = false;
                this.showBankReferenceNumber = false;
            }
        }
        else if (field === 'Cheque_Number__c') {
            this.chequeNumber = value;
        }
        else if (field === 'Bank_Reference_Number__c') {
            this.bankReferenceNumber = value;
        }
        else if (field === 'Type__c') {
            this.showCharges = false;
            this.amount = '';
            this.isAmountDisabled = false;
            this.type = value;
            if (this.type === 'Booking') {
                this.amount = this.opportunity.BookingAmount;
                this.isAmountDisabled = true;
            }
            if (this.type === 'Reservation') {
                this.amount = this.opportunity.ReservationAmount;
                this.isAmountDisabled = true;
            }
            if (this.type === 'Charges') {
                this.isAmountDisabled = true;
                this.showCharges = true;
                this.calcuateCharges();
            }
        }
    }

    calcuateCharges() {
        getCharges({ opportunityId: this.recordId })
            .then(result => {
                this.charges = result.map(item => {
                    return {
                        ...item,
                        isSelected: false,
                        isDisabled: item.Is_Charges_Paid__c
                    };
                });
                this.showCharges = true;
            })
            .catch(error => {
                console.error(error);
            });
    }

    handleCheckboxChange(event) {
        const chargeId = event.target.dataset.id;
        const checked = event.target.checked;
        this.charges = this.charges.map(item => {
            if (item.Id === chargeId) {
                item.isSelected = checked;
            }
            return item;
        });
        this.calculateTotal();
    }

    calculateTotal() {
        let total = 0;
        this.charges.forEach(item => {
            if (item.isSelected) {
                total += item.Amount__c;
            }
        });
        this.amount = total;
    }

    goToReceiptForm() {
        if (this.selectedReceiptType == null || '') {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: 'Please Select Receipt type first',
                    variant: 'error'
                })
            );
        }
        else {
            this.showReceiptType = false;
            this.showReceiptForm = true;
        }
    }

    previous() {
        this.showReceiptType = true;
        this.showReceiptForm = false;
    }

    saveReceipt() {
        let refundDue = parseFloat(this.opportunity.AmountDueToRefund) || 0;
        let enteredAmount = parseFloat(this.amount) || 0;
        let selectedChargeIds = [];
        if (this.type === 'Charges') {
            this.charges.forEach(item => {
                if (item.isSelected && !item.Paid__c) {
                    selectedChargeIds.push(item.Id);
                }
            });
            if (selectedChargeIds.length === 0) {
                this.showWarning('Please select at least one charge.');
                return;
            }
        }

        if (enteredAmount > refundDue && this.selectedReceiptType == 'Refund') {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: 'Refund amount is higher than total due amount ',
                    variant: 'error'
                })
            );
            return;
        }

        const fields = {
            Bank_Reference_Number__c: this.bankReferenceNumber,
            Cheque_Number__c: this.chequeNumber,
            Amount__c: this.amount,
            Payment_Date__c: this.paymentDate,
            Payment_Type__c: this.paymentType,
            Type__c: this.type,
            Receipt_Type__c: 'Payment',
            Opportunity__c: this.recordId
        };

        for (let key in fields) {
            if (key === 'Cheque_Number__c' && this.paymentType !== 'Cheque') {
                continue;
            }
            if (key === 'Bank_Reference_Number__c' && this.paymentType !== 'Net Banking') {
                continue;
            }
            if (!fields[key] || fields[key].toString().trim() === '') {
                this.showWarning('Please fill in all required fields before saving.');
                return;
            }
        }

        if (this.type === 'Booking' && this.opportunity.IsBookingAmountPaid === true) {
            this.showError('Booking Amount is already paid for this unit.');
            return;
        }
        if (this.type === 'Reservation' && this.opportunity.IsReservationAmountPaid === true) {
            this.showError('Reservation Amount is already paid for this unit.');
            return;
        }
        if (this.type === 'Installment' && Number(this.amount) > Number(this.opportunity.TotalRemainingAmount)
            && this.opportunity.TotalRemainingAmount != 0) {
            this.showError('Amount is higher than total remaining amount.');
            return;
        }
        if (this.type === 'Installment' && this.opportunity.TotalRemainingAmount === 0) {
            this.showError('All amount are already paid.');
            return;
        }

        createPaymentReceipt({ fields, chargeIds: selectedChargeIds })
            .then(result => {
                this.receiptId = result.Id;
                this.handleFilePreview();
            })
            .catch(error => {
                console.error('Error saving receipt:', error);
                this.showError('Failed to save receipt. Please try again.');
            });
    }

    processPayment() {
        createPaymentReceipt({ receiptId: this.receiptId })
            .then(result => {
                this.pdfUrl = result;
            })
            .catch(error => {
                console.error('Error fetching PDF URL:', error);
            });
    }
    // ── Mobile: open the PDF in a new browser tab ─────────────────────────────

    handleOpenPdfMobile() {
        this.handleOpenInBrowser();
    }
    handleFilePreview() {
        this.showSuccess('Receipt created successfully!');

        getReceiptPDFUrl({
            receiptId: this.receiptId,
            isMobile: this.isMobile
        })
            .then(result => {
                this.pdfUrl = result.iframeUrl;
                this.pdfDownloadUrl = result.downloadUrl;

                if (this.isMobile && result.publicUrl) {
                    this.pdfDownloadUrl = result.publicUrl;
                }

                this.showReceipt = true;
                this.showReceiptType = false;
                this.showReceiptForm = false;
            })
            .catch(error => {
                console.error('Error fetching PDF URL:', error);
                this.showError('Failed to generate receipt preview.');
            });

        document.body.classList.add('modal-open');
    }
    sendEmailToCustomer() {
        sendReceiptToCustomer({ receiptId: this.receiptId, opportunityId: this.recordId })
            .then(() => {
                this.showSuccess('Payment receipt sent to the customer successfully.');
                this.handleClosePreview();
            })
            .catch((error) => {
                this.showError(error.message || 'Failed to send receipt email.');
            });
    }

    sendEmailToInternalUser() {
        this.isUserModalOpen = true;
        this.isUserLoading = true;

        getActiveUsers()
            .then(result => {
                this.userData = result.map(user => ({
                    ...user,
                    profileName: user.Profile ? user.Profile.Name : ''
                }));
            })
            .catch(error => {
                console.error(error);
                this.showError(error.message || 'Failed to load users.');
            })
            .finally(() => {
                this.isUserLoading = false;
            });
    }

    handleUserSelection(event) {
        this.selectedUsers = event.detail.selectedRows;
    }

    closeUserModal() {
        this.isUserModalOpen = false;
    }

    handleEmailSend() {
        const emails = this.selectedUsers.map(user => user.Email);
        sendReceiptToInternalUsers({
            receiptId: this.receiptId,
            opportunityId: this.recordId,
            userEmails: emails
        })
            .then(() => {
                this.showSuccess('Payment receipt sent to the users successfully.');
                this.isUserModalOpen = false;
            })
            .catch(error => {
                console.error(error);
                this.showError(error.message || 'Failed to send email.');
            });
    }

    showError(message) {
        this.dispatchEvent(
            new ShowToastEvent({ title: 'Error', message, variant: 'error' })
        );
    }

    showWarning(message) {
        this.dispatchEvent(
            new ShowToastEvent({ title: 'Warning', message, variant: 'warning' })
        );
    }

    showSuccess(message) {
        this.dispatchEvent(
            new ShowToastEvent({ title: 'Success', message, variant: 'success' })
        );
    }

    handleClosePreview() {
        this.dispatchEvent(new CloseActionScreenEvent());
        setTimeout(() => {
            window.location.reload();
        }, 500);
    }
    // handleOpenInBrowser() { fail for android
    //     if (!this.pdfDownloadUrl) {
    //         this.showError('Receipt link is not available.');
    //         return;
    //     }

    //     window.open(this.pdfDownloadUrl, '_blank');
    // }
     handleOpenInBrowser() {
       // event.stopPropagation();

        const url = this.pdfDownloadUrl;

        if (!url) {
            this.showToast('Error', 'Receipt is not available', 'error');
            return;
        }

        const link = document.createElement('a');
        link.href = url;
        link.target = '_self';
        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);
    }
    handleCancel() {
        this.dispatchEvent(new CloseActionScreenEvent());

        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.recordId,
                actionName: 'view'
            }
        });
    }
}