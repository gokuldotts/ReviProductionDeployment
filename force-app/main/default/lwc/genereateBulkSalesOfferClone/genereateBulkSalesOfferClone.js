import { LightningElement, track, api, wire } from 'lwc';
import createPaymentPlanApproval from '@salesforce/apex/AddPropertyControllerClone.createPaymentPlanApproval';
import getSelectedUnit from '@salesforce/apex/AddPropertyControllerClone.getSelectedUnit';
import getApprovalRecords from '@salesforce/apex/AddPropertyControllerClone.getApprovalRecords';
import getSalesOfferPDFUrl from '@salesforce/apex/AddPropertyControllerClone.getSalesOfferPDFUrl';
import sendEmailToCustomer from '@salesforce/apex/AddPropertyControllerClone.sendEmailToCustomer';
import createContentDistributionForPreview from '@salesforce/apex/AddPropertyControllerClone.createContentDistributionForPreview';
import deletePreviousPreviewFile from '@salesforce/apex/AddPropertyControllerClone.deletePreviousPreviewFile';
import getApprovalData from '@salesforce/apex/PaymentPlanApprovalController.getApprovalData';

import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import modal from '@salesforce/resourceUrl/custommodalcss';
import { loadStyle } from 'lightning/platformResourceLoader';
import { CurrentPageReference, NavigationMixin } from 'lightning/navigation';
import { getRecord } from 'lightning/uiRecordApi';
import USER_ID from '@salesforce/user/Id';
import { getObjectInfo, getPicklistValues } from 'lightning/uiObjectInfoApi';
import OPPORTUNITY_OBJECT from '@salesforce/schema/Opportunity';
import PAYMENT_TYPE_FIELD from '@salesforce/schema/Opportunity.Payment_Type__c';
import PAYMENT_PLAN_FIELD from '@salesforce/schema/Opportunity.Payment_Plans__c';
import FORM_FACTOR from '@salesforce/client/formFactor';

const FIELDS = ['User.Profile.Name'];

export default class GenereateBulkSalesOfferClone extends NavigationMixin(LightningElement) {
    @api recordId;

    @track fullRecords = [];
    @track paginatedRecords = [];
    @track previewTableData = [];
    @track approvalTableData = [];

    @track paymentTypeOptions = [];
    @track isApprovalModalOpen = false;
    @track showSalesOffer = false;
    @track selectedUnit = false;
    @track pdfUrl;
    @track showMobileSendBar = false;
    @track mobileSendUnitName = '';

    selectedUnitId;
    selectedPaymentPlan;
    previewedContentVersionId = null;
    previewedContentDocumentId = null;
    mobilePreviewUrl = null;

    isPreviewModalOpen = false;
    errorMessage = false;
    profileName;
    isLoading = false;
    approvalMap = {};
    allPaymentPlanValues;

    currentPage = 1;
    pageSize = 50;
    totalPages = 0;
    totalRecords = 0;
    startRecord = 0;
    endRecord = 0;

    previewColumns = [
        { label: 'Unit Number', fieldName: 'unitName', type: 'text' },
        { label: 'Payment Type', fieldName: 'paymentType', type: 'text' },
        { label: 'Payment Plan', fieldName: 'paymentPlan', type: 'text' },
        {
            type: 'button',
            typeAttributes: {
                label: 'Preview',
                name: 'preview',
                variant: 'brand',
                disabled: { fieldName: 'isPreviewDisabled' }
            }
        }
    ];

    approvalColumns = [
        { label: 'Unit Number', fieldName: 'unitName' },
        { label: 'Unit Status', fieldName: 'unitStatus' },
        { label: 'Payment Plan', fieldName: 'paymentPlan' },
        { label: 'Approval Status', fieldName: 'status' },
        { label: 'Comment', fieldName: 'comment' },
        {
            type: 'button',
            typeAttributes: {
                label: 'Preview',
                name: 'preview',
                variant: 'brand',
                disabled: { fieldName: 'isPreviewDisabled' }
            }
        }
    ];

    @wire(getObjectInfo, { objectApiName: OPPORTUNITY_OBJECT })
    objectInfo;

    @wire(getPicklistValues, {
        recordTypeId: '$objectInfo.data.defaultRecordTypeId',
        fieldApiName: PAYMENT_TYPE_FIELD
    })
    paymentTypePicklist({ data }) {
        if (data) {
            this.paymentTypeOptions = data.values;
            this.fullRecords = this.fullRecords.map(row => ({
                ...row,
                paymentTypeOptions: this.paymentTypeOptions
            }));
            this.updatePagination();
        }
    }

    @wire(getPicklistValues, {
        recordTypeId: '$objectInfo.data.defaultRecordTypeId',
        fieldApiName: PAYMENT_PLAN_FIELD
    })
    paymentPlanPicklist({ data }) {
        if (data) {
            this.allPaymentPlanValues = data;
        }
    }

    @wire(getRecord, { recordId: USER_ID, fields: FIELDS })
    wiredUser({ data, error }) {
        if (data) {
            this.profileName = data.fields.Profile.value.fields.Name.value;
        } else if (error) {
            console.error(error);
        }
    }

    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        if (currentPageReference && !this.recordId && currentPageReference.state.recordId) {
            this.recordId = currentPageReference.state.recordId;
        }
    }

    get isData() {
        return this.fullRecords.length > 0;
    }

    connectedCallback() {
        loadStyle(this, modal);

        getSelectedUnit({ oppId: this.recordId })
            .then(result => {
                if (result && result.length > 0) {
                    this.selectedUnit = true;
                    const mappedResult = result.map(unit => ({
                        ...unit,
                        unitUrl: '/lightning/r/Unit__c/' + unit.Id + '/view'
                    }));
                    this.handleRecordFetch({ detail: mappedResult });
                }
            })
            .catch(error => console.error(error));

        this.loadApprovalData();
    }

    loadApprovalData() {
        getApprovalRecords({ oppId: this.recordId })
            .then(result => {
                this.approvalMap = {};
                result.forEach(rec => {
                    const key = rec.Unit__r.Name + '_' + rec.Payment_Plan__r.Name;
                    this.approvalMap[key] = rec.Approval_Status__c;
                });
            })
            .catch(error => console.error(error));
    }

    updateApprovalStatus(row) {
        if (!row.Payment_Plans__c) {
            row.Approval_Status__c = '';
            return;
        }

        const key = row.Name + '_' + row.Payment_Plans__c;
        row.Approval_Status__c = this.approvalMap[key] || '';
    }

    handleRecordFetch(event) {
        this.fullRecords = event.detail.map(row => {
            const newRow = {
                ...row,
                formattedSellingPrice: row.Selling_Price__c
                    ? Number(row.Selling_Price__c).toLocaleString('en-US', {
                        minimumFractionDigits: 2,
                        maximumFractionDigits: 2
                    })
                    : '0.00',
                paymentTypeOptions: this.paymentTypeOptions,
                paymentPlanOptionsRow: [],
                Approval_Status__c: '',
                cardClass: 'unit-card'
            };

            this.updateApprovalStatus(newRow);
            return newRow;
        });

        this.errorMessage = this.fullRecords.length === 0;
        this.totalRecords = this.fullRecords.length;
        this.totalPages = Math.ceil(this.totalRecords / this.pageSize);
        this.currentPage = 1;
        this.updatePagination();
    }

    handleRowCheckbox(event) {
        const rowId = event.target.dataset.id;
        const checked = event.target.checked;

        this.fullRecords = this.fullRecords.map(row => {
            if (row.Id === rowId) {
                return {
                    ...row,
                    isSelected: checked,
                    cardClass: 'unit-card' + (checked ? ' is-selected' : '')
                };
            }
            return row;
        });

        this.updatePagination();
    }

    handleSelectAll(event) {
        const checked = event.target.checked;

        this.fullRecords = this.fullRecords.map(row => ({
            ...row,
            isSelected: checked,
            cardClass: 'unit-card' + (checked ? ' is-selected' : '')
        }));

        this.updatePagination();
    }

    handlePicklistChange(event) {
        const value = event.target.value;
        const rowId = event.target.dataset.id;
        const field = event.target.dataset.field;

        if (field === 'Payment_Type__c') {
            const controllerValues = this.allPaymentPlanValues.controllerValues;
            const key = controllerValues[value];

            const filteredOptions = this.allPaymentPlanValues.values
                .filter(option => option.validFor.includes(key))
                .map(option => ({
                    label: option.label,
                    value: option.value
                }));

            this.fullRecords = this.fullRecords.map(row => {
                if (row.Id === rowId) {
                    return {
                        ...row,
                        Payment_Type__c: value,
                        Payment_Plans__c: null,
                        paymentPlanOptionsRow: filteredOptions,
                        Approval_Status__c: ''
                    };
                }
                return row;
            });
        }

        if (field === 'Payment_Plans__c') {
            this.fullRecords = this.fullRecords.map(row => {
                if (row.Id === rowId) {
                    const updatedRow = {
                        ...row,
                        Payment_Plans__c: value
                    };
                    this.updateApprovalStatus(updatedRow);
                    return updatedRow;
                }
                return row;
            });
        }

        this.updatePagination();
    }

    getSelectedUnitsData() {
        return this.fullRecords
            .filter(row => row.isSelected)
            .map(row => ({
                opportunityId: this.recordId,
                unitId: row.Id,
                unitName: row.Name,
                paymentType: row.Payment_Type__c,
                paymentPlan: row.Payment_Plans__c,
                approvalStatus: row.Approval_Status__c
            }));
    }

    // handleSalesOffer() {
    //     this.isLoading = true;

    //     const selectedData = this.getSelectedUnitsData();

    //     if (!selectedData.length) {
    //         this.showToast('Error', 'Please select at least one unit', 'error');
    //         this.isLoading = false;
    //         return;
    //     }

    //     const hasNoPaymentPlan = selectedData.some(row => !row.paymentPlan);
    //     if (hasNoPaymentPlan) {
    //         this.showToast('Error', 'Please select Payment Plan for all selected units', 'error');
    //         this.isLoading = false;
    //         return;
    //     }

    //     const hasPending = selectedData.some(row => row.approvalStatus === 'Pending');
    //     if (hasPending) {
    //         this.showToast(
    //             'Error',
    //             'You cannot generate Sales Offer for units with Pending Payment Plan Approval.',
    //             'error'
    //         );
    //         this.isLoading = false;
    //         return;
    //     }

    //     this.previewTableData = selectedData.map(row => ({
    //         id: row.unitId,
    //         unitName: row.unitName,
    //         paymentType: row.paymentType,
    //         paymentPlan: row.paymentPlan,

    //         isPreviewDisabled: row.paymentPlan !== '60-40 Payment Plan' && row.approvalStatus !== 'Approved',

    //         previewButtonDisabled: row.paymentPlan !== '60-40 Payment Plan' && row.approvalStatus !== 'Approved',
    //         openPdfDisabled: true,
    //         pdfUrl: null,
    //         isLoadingPreview: false
    //     }));

    //     this.isPreviewModalOpen = true;
    //     this.isLoading = false;

    //     const approvalRows = selectedData.filter(row =>
    //         row.paymentPlan !== '60-40 Payment Plan' && row.approvalStatus !== 'Approved'
    //     );

    //     if (!approvalRows.length) {
    //         return;
    //     }

    //     const payload = approvalRows.map(row => ({
    //         unitId: row.unitId,
    //         unitNumber: row.unitName,
    //         opportunityId: this.recordId,
    //         paymentPlan: row.paymentPlan
    //     }));

    //     this.isLoading = true;

    //     createPaymentPlanApproval({ approvalList: JSON.stringify(payload) })
    //         .then(() => {
    //             this.showToast('Success', 'Selected units have been submitted for approval successfully.', 'success');
    //         })
    //         .catch(error => {
    //             console.error(error);
    //             this.showToast('Error', 'Failed to create approval records', 'error');
    //         })
    //         .finally(() => {
    //             this.isLoading = false;
    //         });
    // }
    handleSalesOffer() {
        this.isLoading = true;

        const selectedData = this.getSelectedUnitsData();

        if (!selectedData.length) {
            this.showToast('Error', 'Please select at least one unit', 'error');
            this.isLoading = false;
            return;
        }

        const hasNoPaymentPlan = selectedData.some(row => !row.paymentPlan);
        if (hasNoPaymentPlan) {
            this.showToast('Error', 'Please select Payment Plan for all selected units', 'error');
            this.isLoading = false;
            return;
        }

        this.previewTableData = selectedData.map(row => {
            console.log('row.paymentPlan==>', row.paymentPlan);
            //const canPreview =  row.paymentPlan === 'Investor Payment Plan 2' || row.paymentPlan === 'Investor Payment Plan' || row.approvalStatus === 'Approved';
             const isInvestorPlan = row.paymentPlan === 'Investor Payment Plan' || 
                           row.paymentPlan === 'Investor Payment Plan 2';

            const canPreview = !isInvestorPlan || row.approvalStatus === 'Approved';
            console.log('canPreview ==> ' + canPreview);

            return {
                id: row.unitId,
                unitName: row.unitName,
                paymentType: row.paymentType,
                paymentPlan: row.paymentPlan,

                canPreview: canPreview,
                previewGenerated: false,

                // isPreviewDisabled: canPreview,
                // previewButtonDisabled: canPreview,
                isPreviewDisabled: !canPreview,
                previewButtonDisabled: !canPreview,
                openPdfDisabled: true,
                pdfUrl: null,
                isLoadingPreview: false
            };
        });

        this.isPreviewModalOpen = true;
        this.isLoading = false;

        const approvalRows = selectedData.filter(row =>
            (row.paymentPlan === 'Investor Payment Plan' ||
                row.paymentPlan === 'Investor Payment Plan 2') &&
            row.approvalStatus !== 'Approved'
        );

        if (!approvalRows.length) {
            return;
        }

        const payload = approvalRows.map(row => ({
            unitId: row.unitId,
            unitNumber: row.unitName,
            opportunityId: this.recordId,
            paymentPlan: row.paymentPlan
        }));
            this.isLoading = true;
            createPaymentPlanApproval({ approvalList: JSON.stringify(payload) })
                .then(() => {
                    this.showToast('Success', 'Selected units have been submitted for approval successfully.', 'success');
                })
                .catch(error => {
                    console.error(error);
                    this.showToast('Error', 'Failed to create approval records', 'error');
                })
                .finally(() => {
                    this.isLoading = false;
                });


    }


    handlePreviewRow(event) {
        this.isLoading = true;

        const row = event.detail.row;
        this.selectedUnitId = row.id || row.unitId;
        this.selectedPaymentPlan = row.paymentPlan;

        getSalesOfferPDFUrl({
            paymentPlan: row.paymentPlan,
            unitId: this.selectedUnitId
        })
            .then(result => {
                this.pdfUrl = result;
                this.showSalesOffer = true;
            })
            .catch(error => {
                console.error(error);
                this.showToast('Error', 'Unable to generate preview.', 'error');
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    handleApprovalUnit() {
        this.isApprovalModalOpen = true;
        this.isLoading = true;

        getApprovalData({ opportunityId: this.recordId })
            .then(result => {
                this.approvalTableData = result.map(row => ({
                    ...row,

                    // row.id is Unit Id from Apex
                    unitId: row.id,
                    isApproved: row.status === 'Approved',
                    previewGenerated: false,

                    isPreviewDisabled: row.status !== 'Approved',
                    previewButtonDisabled: row.status !== 'Approved',
                    openPdfDisabled: true,
                    pdfUrl: null,
                    isLoadingPreview: false
                }));
            })
            .catch(error => {
                console.error(error);
                this.showToast('Error', 'Unable to load approval units.', 'error');
            })
            .finally(() => {
                this.isLoading = false;
            });
    }
    handleApprovalPreviewPopup(event) {
        const unitId = event.currentTarget.dataset.id;
        const paymentPlan = event.currentTarget.dataset.plan;

        if (!unitId || !paymentPlan) {
            this.showToast('Error', 'Missing Unit or Payment Plan from approval row.', 'error');
            return;
        }

        const selectedApprovalRow = this.approvalTableData.find(row => row.id === unitId);

        this.previewTableData = [{
            id: unitId,
            unitName: selectedApprovalRow ? selectedApprovalRow.unitName : '',
            paymentType: '',
            paymentPlan: paymentPlan,
            previewButtonDisabled: false,
            openPdfDisabled: true,
            pdfUrl: null,
            isLoadingPreview: false
        }];

        this.selectedUnitId = unitId;
        this.selectedPaymentPlan = paymentPlan;

        this.isApprovalModalOpen = false;
        this.isPreviewModalOpen = true;
    }
    // handlePreviewRowMobile(event) {
    //     const unitId = event.currentTarget.dataset.id;
    //     const paymentPlan = event.currentTarget.dataset.plan;

    //     if (!unitId || !paymentPlan) {
    //         this.showToast('Error', 'Missing Unit or Payment Plan.', 'error');
    //         console.error('Preview Missing Data => ', {
    //             unitId: unitId,
    //             paymentPlan: paymentPlan
    //         });
    //         return;
    //     }

    //     this.selectedUnitId = unitId;
    //     this.selectedPaymentPlan = paymentPlan;
    //     this.isLoading = true;

    //     this.previewTableData = this.previewTableData.map(row => {
    //         if (row.id === unitId) {
    //             return { ...row, isLoadingPreview: true };
    //         }
    //         return row;
    //     });

    //     this._deletePreviousPreviewIfNeeded()
    //         .then(() => {
    //             return createContentDistributionForPreview({
    //                 paymentPlan: paymentPlan,
    //                 unitId: unitId,
    //                 opportunityId: this.recordId
    //             });
    //         })
    //         .then(result => {
    //             this.previewedContentVersionId = result.contentVersionId;
    //             this.previewedContentDocumentId = result.contentDocumentId;
    //             this.mobilePreviewUrl = result.publicDownloadUrl;

    //             this.previewTableData = this.previewTableData.map(row => {
    //                 if (row.id === unitId) {
    //                     return {
    //                         ...row,
    //                         pdfUrl: result.publicDownloadUrl,
    //                         previewButtonDisabled: true,
    //                         openPdfDisabled: false,
    //                         isLoadingPreview: false
    //                     };
    //                 }
    //                 return row;
    //             });

    //             const row = this.previewTableData.find(item => item.id === unitId);
    //             this.mobileSendUnitName = row ? row.unitName : '';

    //             this.showMobileSendBar = true;
    //         })
    //         .catch(error => {
    //             console.error('Preview error:', JSON.stringify(error));
    //             const msg = error?.body?.message || 'Unable to generate preview. Please try again.';
    //             this.showToast('Error', msg, 'error');
    //         })
    //         .finally(() => {
    //             this.isLoading = false;
    //         });
    // }
    handlePreviewRowMobile(event) {
        const unitId = event.currentTarget.dataset.id;
        const paymentPlan = event.currentTarget.dataset.plan;

        if (!unitId || !paymentPlan) {
            this.showToast('Error', 'Missing Unit or Payment Plan.', 'error');
            return;
        }

        this.selectedUnitId = unitId;
        this.selectedPaymentPlan = paymentPlan;
        this.isLoading = true;

        this.previewTableData = this.previewTableData.map(row => {
            if (row.id === unitId) {
                return {
                    ...row,
                    isLoadingPreview: true
                };
            }
            return row;
        });

        this._deletePreviousPreviewIfNeeded()
            .then(() => {
                return createContentDistributionForPreview({
                    paymentPlan: paymentPlan,
                    unitId: unitId,
                    opportunityId: this.recordId
                });
            })
            .then(result => {
                this.previewedContentVersionId = result.contentVersionId;
                this.previewedContentDocumentId = result.contentDocumentId;
                this.mobilePreviewUrl = result.publicDownloadUrl;

                this.previewTableData = this.previewTableData.map(row => {
                    if (row.id === unitId) {
                        return {
                            ...row,
                            pdfUrl: result.publicDownloadUrl,
                            previewGenerated: true,
                            previewButtonDisabled: true,
                            openPdfDisabled: false,
                            isLoadingPreview: false
                        };
                    }
                    return row;
                });

                const selectedRow = this.previewTableData.find(row => row.id === unitId);
                this.mobileSendUnitName = selectedRow ? selectedRow.unitName : '';
                this.showMobileSendBar = true;
            })
            .catch(error => {
                console.error('Preview error:', JSON.stringify(error));
                const msg = error?.body?.message || 'Unable to generate preview. Please try again.';
                this.showToast('Error', msg, 'error');

                this.previewTableData = this.previewTableData.map(row => {
                    if (row.id === unitId) {
                        return {
                            ...row,
                            isLoadingPreview: false
                        };
                    }
                    return row;
                });
            })
            .finally(() => {
                this.isLoading = false;
            });
    }
    updateMobilePreviewRow(source, unitId, pdfUrl) {
        if (source === 'approval') {
            this.approvalTableData = this.approvalTableData.map(row => {
                if (row.unitId === unitId) {
                    return {
                        ...row,
                        pdfUrl: pdfUrl,
                        previewButtonDisabled: true,
                        openPdfDisabled: false
                    };
                }
                return row;
            });
        } else {
            this.previewTableData = this.previewTableData.map(row => {
                if (row.id === unitId) {
                    return {
                        ...row,
                        pdfUrl: pdfUrl,
                        previewButtonDisabled: true,
                        openPdfDisabled: false
                    };
                }
                return row;
            });
        }
    }

    markRowLoading(source, unitId, isLoadingPreview) {
        if (source === 'approval') {
            this.approvalTableData = this.approvalTableData.map(row => {
                if (row.unitId === unitId) {
                    return {
                        ...row,
                        isLoadingPreview: isLoadingPreview
                    };
                }
                return row;
            });
        } else {
            this.previewTableData = this.previewTableData.map(row => {
                if (row.id === unitId) {
                    return {
                        ...row,
                        isLoadingPreview: isLoadingPreview
                    };
                }
                return row;
            });
        }
    }

    // handleOpenPreviewUrl(event) {
    //     const url = event.target.dataset.url || this.mobilePreviewUrl;

    //     if (!url) {
    //         this.showToast('Error', 'Please click Preview first.', 'error');
    //         return;
    //     }

    //     window.open(url, '_blank');
    // }
    handleOpenPreviewUrl(event) {
        event.stopPropagation();

        const url = event.currentTarget.dataset.url || this.mobilePreviewUrl;

        if (!url) {
            this.showToast('Error', 'Please click Preview first.', 'error');
            return;
        }

        const link = document.createElement('a');
        link.href = url;
        link.target = '_self';
        link.download = 'SalesOffer.pdf';

        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);
    }

    sendOfferToCustomer() {
        this.isLoading = true;

        const payload = {
            paymentPlan: this.selectedPaymentPlan,
            opportunityId: this.recordId,
            unitId: this.selectedUnitId
        };

        if (FORM_FACTOR === 'Small' && this.previewedContentVersionId) {
            payload.contentVersionId = this.previewedContentVersionId;
        }

        sendEmailToCustomer(payload)
            .then(() => {
                this.showMobileSendBar = false;
                this.previewedContentVersionId = null;
                this.previewedContentDocumentId = null;
                this.showToast('Success', 'Sales Offer sent to the customer successfully.', 'success');
                this.dispatchEvent(new CloseActionScreenEvent());
            })
            .catch(error => {
                console.error(error);
                this.showToast('Error', 'Unable to send Sales Offer.', 'error');
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    discardMobilePreviewed() {
        this._deletePreviousPreviewIfNeeded()
            .then(() => {
                this.showMobileSendBar = false;
                this.mobilePreviewUrl = null;
                this.showToast('Info', 'Preview discarded. File has been removed.', 'info');
            });
    }

    _deletePreviousPreviewIfNeeded() {
        if (!this.previewedContentDocumentId) {
            return Promise.resolve();
        }

        return deletePreviousPreviewFile({
            contentDocumentId: this.previewedContentDocumentId
        })
            .catch(error => {
                console.warn('Could not delete previous preview file:', error);
            })
            .finally(() => {
                this.previewedContentVersionId = null;
                this.previewedContentDocumentId = null;
            });
    }

    closePreviewModal() {
        this._deletePreviousPreviewIfNeeded();
        this.showMobileSendBar = false;
        this.isPreviewModalOpen = false;
        this.selectedUnit = false;
        window.location.reload();
    }

    closeApprovalModal() {
        this.isApprovalModalOpen = false;
    }

    closeSalesOfferModal() {
        this.showSalesOffer = false;
    }

    updatePagination() {
        const startIdx = (this.currentPage - 1) * this.pageSize;
        const endIdx = this.currentPage * this.pageSize;

        this.paginatedRecords = this.fullRecords.slice(startIdx, endIdx);
        this.startRecord = this.totalRecords === 0 ? 0 : startIdx + 1;
        this.endRecord = Math.min(endIdx, this.totalRecords);
    }

    get isFirstPage() {
        return this.currentPage <= 1;
    }

    get isLastPage() {
        return this.currentPage >= this.totalPages;
    }

    goToFirst() {
        if (!this.isFirstPage) {
            this.currentPage = 1;
            this.updatePagination();
        }
    }

    goToPrevious() {
        if (!this.isFirstPage) {
            this.currentPage -= 1;
            this.updatePagination();
        }
    }

    goToNext() {
        if (!this.isLastPage) {
            this.currentPage += 1;
            this.updatePagination();
        }
    }

    goToLast() {
        if (!this.isLastPage) {
            this.currentPage = this.totalPages;
            this.updatePagination();
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant,
                mode: 'dismissable'
            })
        );
    }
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
    sendOfferToCustomerMobileRow(event) {
        const unitId = event.currentTarget.dataset.id;
        const pdfUrl = event.currentTarget.dataset.url;

        this.selectedUnitId = unitId;
        this.mobilePreviewUrl = pdfUrl;

        this.sendOfferToCustomer();
    }
    handleApprovalPreviewDirect(event) {
        const unitId = event.currentTarget.dataset.id;
        const paymentPlan = event.currentTarget.dataset.plan;

        if (!unitId || !paymentPlan) {
            this.showToast('Error', 'Missing Unit or Payment Plan.', 'error');
            return;
        }

        this.selectedUnitId = unitId;
        this.selectedPaymentPlan = paymentPlan;
        this.isLoading = true;

        this.approvalTableData = this.approvalTableData.map(row => {
            if (row.id === unitId) {
                return {
                    ...row,
                    isLoadingPreview: true
                };
            }
            return row;
        });

        this._deletePreviousPreviewIfNeeded()
            .then(() => {
                return createContentDistributionForPreview({
                    paymentPlan: paymentPlan,
                    unitId: unitId,
                    opportunityId: this.recordId
                });
            })
            .then(result => {
                this.previewedContentVersionId = result.contentVersionId;
                this.previewedContentDocumentId = result.contentDocumentId;
                this.mobilePreviewUrl = result.publicDownloadUrl;

                this.approvalTableData = this.approvalTableData.map(row => {
                    if (row.id === unitId) {
                        return {
                            ...row,
                            pdfUrl: result.publicDownloadUrl,
                            previewGenerated: true,
                            previewButtonDisabled: true,
                            openPdfDisabled: false,
                            isLoadingPreview: false
                        };
                    }
                    return row;
                });
            })
            .catch(error => {
                console.error('Approval Preview error:', JSON.stringify(error));
                const msg = error?.body?.message || 'Unable to generate preview. Please try again.';
                this.showToast('Error', msg, 'error');
            })
            .finally(() => {
                this.isLoading = false;
            });
    }
}