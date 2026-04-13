import { LightningElement, api, wire, track } from 'lwc';
import getOpportunityDetails from '@salesforce/apex/DiscountController.getOpportunityDetails';
import saveDiscount from '@salesforce/apex/DiscountController.saveDiscount';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class CreateDiscount extends LightningElement {
    @api recordId;
    @track opportunity = {};
    @track discount = {};
    unit;
    type;
    basePrice;
    marketPrice;
    marketPriceSQ_FT;
    totalAreaSQ_FT;
    opportunityName;
    discountAmount = 0;
    discountPercentage;
    unitMarketPriceAfterDiscount = 0;

    get options() {
        return [
            { label: 'Percentage', value: 'Percentage' },
            { label: 'Amount', value: 'Amount' },
            { label: 'SQ FT', value: 'SQ FT' },
        ];
    }


    @wire(getOpportunityDetails, { opportunityId: '$recordId' })
    wiredOpp({ data, error }) {
        if (data) {
            console.log('data---->', data);
            this.opportunityName = data.Name;
            this.unit = data.Unit__r ? data.Unit__r.Name : '';
            this.discount.Unit__c = data.Unit__c;
            this.marketPriceSQ_FT = data.Unit__r.Market_Price_Per_SQ_FT__c; 
            this.totalAreaSQ_FT = data.Unit__r.Total_Area_SQ_FT__c;
            this.basePrice = data.Unit__r ? data.Unit__r.Total_Base_Price__c : 0;
            this.marketPrice = data.Unit__r ? data.Unit__r.Selling_Price__c : 0;
            this.discount.Opportunity__c = data.Id;
            this.discount.Unit_Base_Price__c = this.basePrice;
            this.discount.Unit_Market_Price__c = this.marketPrice;
        } else if (error) {
            console.error(error);
        }
    }

    handleTypeChange(event) {
        this.type = event.detail.value;
        if (this.type === 'Percentage') {
            this.discountAmount = 0;
            this.unitMarketPriceAfterDiscount = 0;
        }if (this.type === 'Amount') {
            this.discountPercentage = null;
            this.discountAmount = 0;
            this.unitMarketPriceAfterDiscount = 0;
        }
        if (this.type === 'SQ FT') {
            this.discountAmount = 0;
            this.discountPercentage = null;
            this.unitMarketPriceAfterDiscount = 0;
        }
    }


    get isPercentage() {
        return this.type === 'Percentage';
    }

    get isAmount() {
        return this.type === 'Amount' || this.type === 'SQ FT';
    }


    handlePercentageChange(event) {
        let value = event.target.value;

        // Remove all non-numeric characters (including %)
        value = value.replace(/[^\d.]/g, '');
        if (value) {
            let numericValue = parseFloat(value);

            // If value is invalid or out of range
            if (isNaN(numericValue) || numericValue < 0 || numericValue > 100) {
                this.discountPercentage = '';
                event.target.setCustomValidity('Percentage must be between 0 and 100.');
            } else {
                this.discountPercentage = numericValue + '%';
                event.target.setCustomValidity(''); // clear error
                this.unitMarketPriceAfterDiscount = (this.marketPrice - (this.marketPrice / 100 * numericValue)).toFixed(2);
                this.discount.Discount_Amount_to_be_Approved__c = this.marketPrice / 100 * numericValue;
            }
        } else {
            this.discountPercentage = '';
            event.target.setCustomValidity('');
        }
        event.target.reportValidity();
        console.log('this.discountPercentage-->', this.discountPercentage);
    }

    handleAmountChange(event) {
        if(this.type === 'SQ FT'){
                this.discountAmount = parseFloat(event.target.value) || 0;
        this.discount.Discount_Amount_to_be_Approved__c = this.marketPrice - (this.marketPriceSQ_FT - this.discountAmount) * this.totalAreaSQ_FT;
        this.unitMarketPriceAfterDiscount = (this.marketPriceSQ_FT - this.discountAmount) * this.totalAreaSQ_FT;
        }
        else{
        this.discountAmount = parseFloat(event.target.value) || 0;
        this.discount.Discount_Amount_to_be_Approved__c = this.discountAmount;
        this.unitMarketPriceAfterDiscount = (this.marketPrice - this.discountAmount).toFixed(2);

        }
    }

    handleSave() {
        console.log('this.discountPercentage-->', this.discountPercentage);
        this.discount.Unit_Market_Price_After_Discount__c = this.unitMarketPriceAfterDiscount;
        if ((this.type === 'Percentage' && !this.discountPercentage) ||
            ((this.type === 'Amount' || this.type === 'SQ FT') && this.discountAmount === 0)) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error creating Discount',
                    message: 'Please add the Required field',
                    variant: 'error'
                })
            );

        } else {
            saveDiscount({ discount: this.discount })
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
}