
import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import getDonorDashboard from '@salesforce/apex/HopeBridgeDashBoardController.getDonorDashboard';
import getAllAvailableNeeds from '@salesforce/apex/HopeBridgeDashBoardController.getAllAvailableNeeds';
import getVerifiedInstitutions from '@salesforce/apex/HopeBridgeDashBoardController.getVerifiedInstitutions';
import getMyDonations from '@salesforce/apex/HopeBridgeDashBoardController.getMyDonations';
import getMyFoodDonations from '@salesforce/apex/HopeBridgeDashBoardController.getMyFoodDonations';
import getDonorNotifications from '@salesforce/apex/HopeBridgeDashBoardController.getDonorNotifications';
import submitDonation from '@salesforce/apex/HopeBridgeDashBoardController.submitDonation';
import submitFoodDonation from '@salesforce/apex/HopeBridgeDashBoardController.submitFoodDonation';
import cancelDonation from '@salesforce/apex/HopeBridgeDashBoardController.cancelDonation';
import cancelFoodDonation from '@salesforce/apex/HopeBridgeDashBoardController.cancelFoodDonation';
export default class DonorDashboard extends LightningElement {
    donorName = 'Donor';
    dashboardData;
    errorMessage;
    isLoading = true;
    allAvailableNeeds = [];
needsLoading = true;
needsError;
donationType = 'Goods';

handleDonationTypeChange(event) {
    this.donationType = event.target.value;
}

donationAmount = '';

handleDonationAmountChange(event) {
    this.donationAmount = event.target.value;
}

get isMoneyDonation() {
    return this.donationType === 'Money';
}

wiredNeedsResult;
needsSearch = '';
needsCategory = 'All';
needsUrgency = 'All';
needsSort = 'urgency';

@wire(getAllAvailableNeeds)
wiredAvailableNeeds(result) {
    this.wiredNeedsResult = result;
    this.needsLoading = false;

    if (result.data) {
        this.allAvailableNeeds = result.data;
        this.needsError = undefined;
    } else if (result.error) {
        this.allAvailableNeeds = [];
        this.needsError =
            result.error.body?.message || 'Unable to load available needs.';
        console.error('Browse Needs Error:', result.error);
    }
}

get hasAllAvailableNeeds() {
    return this.filteredNeeds.length > 0;
}

get categoryOptions() {
    return [
        { label: 'All Categories', value: 'All' },
        { label: 'Groceries', value: 'Groceries' },
        { label: 'Food', value: 'Food' },
        { label: 'Clothing', value: 'Clothing' },
        { label: 'Books', value: 'Books' },
        { label: 'Education Supplies', value: 'Education Supplies' },
        { label: 'Furniture', value: 'Furniture' },
        { label: 'Medical Supplies', value: 'Medical Supplies' },
        { label: 'Other', value: 'Other' }
    ];
}

get urgencyOptions() {
    return [
        { label: 'All Urgencies', value: 'All' },
        { label: 'Low', value: 'Low' },
        { label: 'Medium', value: 'Medium' },
        { label: 'High', value: 'High' },
        { label: 'Critical', value: 'Critical' }
    ];
}

get sortOptions() {
    return [
        { label: 'Urgency', value: 'urgency' },
        { label: 'Required Date', value: 'date' }
    ];
}

get filteredNeeds() {
    const search = this.needsSearch.trim().toLowerCase();
    const urgencyRank = { Critical: 4, High: 3, Medium: 2, Low: 1 };

    let needs = this.allAvailableNeeds.filter((need) => {
        const matchesSearch = !search
            || (need.name && need.name.toLowerCase().includes(search))
            || (need.institutionName && need.institutionName.toLowerCase().includes(search));
        const matchesCategory = this.needsCategory === 'All'
            || need.category === this.needsCategory;
        const matchesUrgency = this.needsUrgency === 'All'
            || need.urgency === this.needsUrgency;
        return matchesSearch && matchesCategory && matchesUrgency;
    });

    needs = [...needs].sort((first, second) => {
        if (this.needsSort === 'date') {
            const firstDate = first.neededBy ? new Date(first.neededBy).getTime() : Number.MAX_SAFE_INTEGER;
            const secondDate = second.neededBy ? new Date(second.neededBy).getTime() : Number.MAX_SAFE_INTEGER;
            return firstDate - secondDate;
        }

        return (urgencyRank[second.urgency] || 0) - (urgencyRank[first.urgency] || 0);
    });

    return needs;
}

    wiredDashboardResult;

    @wire(getDonorDashboard)
    wiredDashboard(result) {
        this.wiredDashboardResult = result;
        this.isLoading = false;

        if (result.data) {
            this.dashboardData = result.data;
            this.donorName = result.data.donorName || 'Donor';
            this.errorMessage = undefined;
        } else if (result.error) {
            this.dashboardData = undefined;
            this.errorMessage =
                result.error.body?.message || 'Unable to load dashboard data.';
            console.error('Donor Dashboard Error:', result.error);
        }
    }

    get donorInitial() {
        return this.donorName
            ? this.donorName.charAt(0).toUpperCase()
            : 'D';
    }

    get statistics() {
        const data = this.dashboardData || {};

        return [
            {
                label: 'Total Donations',
                value: data.totalDonations ?? 0,
                icon: '♡'
            },
            {
                label: 'Active Pledges',
                value: data.activePledges ?? 0,
                icon: '◷'
            },
            {
                label: 'Delivered',
                value: data.deliveredDonations ?? 0,
                icon: '↓'
            },
            {
                label: 'Acknowledged',
                value: data.acknowledgedDonations ?? 0,
                icon: '✓'
            }
        ];
    }

get recentActivity() {
    return this.dashboardData?.recentActivity || [];
}

get availableNeeds() {
    return this.dashboardData?.availableNeeds || [];
}

get hasRecentActivity() {
    return this.recentActivity.length > 0;
}

get hasAvailableNeeds() {
    return this.availableNeeds.length > 0;
}
activeTab = 'dashboard';
previousTab = 'dashboard';

handleNavigation(event) {
    const nextTab = event.currentTarget.dataset.tab;

    if (nextTab !== this.activeTab) {
        this.previousTab = this.activeTab;
        this.activeTab = nextTab;
    }
}

handleBack() {
    const currentTab = this.activeTab;
    this.activeTab = this.previousTab || 'dashboard';
    this.previousTab = currentTab;
}

get dashboardNavClass() {
    return this.activeTab === 'dashboard' ? 'nav-item active' : 'nav-item';
}

get needsNavClass() {
    return this.activeTab === 'needs' ? 'nav-item active' : 'nav-item';
}

get institutionsNavClass() {
    return this.activeTab === 'institutions' ? 'nav-item active' : 'nav-item';
}

get foodNavClass() {
    return this.activeTab === 'food' ? 'nav-item active' : 'nav-item';
}

get donationsNavClass() {
    return this.activeTab === 'donations' ? 'nav-item active' : 'nav-item';
}

get notificationsNavClass() {
    return this.activeTab === 'notifications' ? 'nav-item active' : 'nav-item';
}

get isDashboard() {
    return this.activeTab === 'dashboard';
}

get isBrowseNeeds() {
    return this.activeTab === 'needs';
}

get isInstitutions() {
    return this.activeTab === 'institutions';
}

get isDonateFood() {
    return this.activeTab === 'food';
}

get isMyDonations() {
    return this.activeTab === 'donations';
}

get isNotifications() {
    return this.activeTab === 'notifications';
}
selectedNeedId;
selectedNeedName = '';
selectedNeedInstitution = '';
selectedNeedUnit = '';
selectedNeedRemaining = '';
donationQuantity = '';
donationDescription = '';
donationAmount = '';
donationPaymentMethod = '';
isSubmitting = false;
donationMessage = '';
donationError = '';

institutions = [];
institutionsLoading = true;
institutionsError;
institutionSearch = '';
institutionTypeFilter = 'All';
foodInstitutionSearch = '';
foodInstitutionCity = '';
selectedFoodInstitution = null;

myDonations = [];
myDonationsLoading = true;
myDonationsError;
donationSearch = '';
donationStatusFilter = 'All';

myFoodDonations = [];
myFoodDonationsLoading = true;
myFoodDonationsError;

notifications = [];
notificationsLoading = true;
notificationsError;

foodInstitutionId = '';
foodName = '';
foodCategory = 'Vegetarian';
foodQuantity = '';
foodUnit = 'Meals';
foodHandoverMode = 'Self Drop-off at Institution';
foodPickupAddress = '';
foodAvailableUntil = '';
foodContactPhone = '';
foodDescription = '';
foodSubmitting = false;
foodMessage = '';
foodError = '';

wiredInstitutionsResult;
@wire(getVerifiedInstitutions)
wiredInstitutions(result) {
    this.wiredInstitutionsResult = result;
    this.institutionsLoading = false;
    if (result.data) {
        this.institutions = result.data;
        this.institutionsError = undefined;
    } else if (result.error) {
        this.institutions = [];
        this.institutionsError = result.error.body?.message || 'Unable to load institutions.';
    }
}

wiredMyDonationsResult;
@wire(getMyDonations)
wiredMyDonations(result) {
    this.wiredMyDonationsResult = result;
    this.myDonationsLoading = false;
    if (result.data) {
        this.myDonations = result.data;
        this.myDonationsError = undefined;
    } else if (result.error) {
        this.myDonations = [];
        this.myDonationsError = result.error.body?.message || 'Unable to load donations.';
    }
}

wiredMyFoodResult;
@wire(getMyFoodDonations)
wiredMyFoodDonations(result) {
    this.wiredMyFoodResult = result;
    this.myFoodDonationsLoading = false;
    if (result.data) {
        this.myFoodDonations = result.data;
        this.myFoodDonationsError = undefined;
    } else if (result.error) {
        this.myFoodDonations = [];
        this.myFoodDonationsError = result.error.body?.message || 'Unable to load food donations.';
    }
}

wiredNotificationsResult;
@wire(getDonorNotifications)
wiredNotifications(result) {
    this.wiredNotificationsResult = result;
    this.notificationsLoading = false;
    if (result.data) {
        this.notifications = result.data;
        this.notificationsError = undefined;
    } else if (result.error) {
        this.notifications = [];
        this.notificationsError = result.error.body?.message || 'Unable to load notifications.';
    }
}

get submitButtonLabel() {
    return this.isSubmitting ? 'Submitting...' : 'Submit Donation';
}

get isDonationForm() {
    return this.activeTab === 'donateForm';
}

get isAccount() {
    return this.activeTab === 'account';
}

get hasNotifications() {
    return this.notifications.length > 0;
}

get paymentOptions() {
    return [
        { label: 'Cash', value: 'Cash' },
        { label: 'UPI', value: 'UPI' },
        { label: 'Bank Transfer', value: 'Bank Transfer' },
        { label: 'Online Payment', value: 'Online Payment' },
        { label: 'Physical Handover', value: 'Physical Handover' }
    ];
}

get institutionTypeOptions() {
    return [
        { label: 'All Types', value: 'All' },
        { label: 'Orphanage', value: 'Orphanage' },
        { label: 'NGO', value: 'NGO' },
        { label: 'Old Age Home', value: 'Old Age Home' },
        { label: 'Shelter Home', value: 'Shelter Home' },
        { label: 'Other', value: 'Other' }
    ];
}

get institutionOptions() {
    return this.institutions
        .filter((institution) => institution.foodAvailability === 'Active')
        .map((institution) => ({
            label: institution.name,
            value: institution.recordId
        }));
}

get hasSelectedFoodInstitution() {
    return Boolean(this.selectedFoodInstitution);
}

get filteredFoodInstitutions() {
    const search = this.foodInstitutionSearch.trim().toLowerCase();
    const city = this.foodInstitutionCity.trim().toLowerCase();
    return this.institutions
        .filter((institution) => institution.verificationStatus === 'Verified')
        .filter((institution) => institution.foodAvailability === 'Active')
        .filter((institution) => {
            const matchesSearch = !search
                || (institution.name && institution.name.toLowerCase().includes(search))
                || (institution.city && institution.city.toLowerCase().includes(search));
            const matchesCity = !city
                || (institution.city && institution.city.toLowerCase().includes(city));
            return matchesSearch && matchesCity;
        })
        .map((institution) => ({
            ...institution,
            locationLabel: [institution.address, institution.city, institution.state]
                .filter((value) => value)
                .join(', ') || 'Location not provided',
            activeHoursLabel: institution.activeHoursStart && institution.activeHoursEnd
                ? `${this.formatInstitutionTime(institution.activeHoursStart)} – ${this.formatInstitutionTime(institution.activeHoursEnd)}`
                : 'Pickup hours not specified'
        }));
}

get hasFilteredFoodInstitutions() {
    return this.filteredFoodInstitutions.length > 0;
}

formatInstitutionTime(value) {
    if (value === null || value === undefined || value === '') return '';

    let hours;
    let minutes;
    const numericValue = Number(value);
    if (Number.isFinite(numericValue) && /^\d+$/.test(String(value))) {
        const totalMinutes = Math.floor(numericValue / 60000);
        hours = Math.floor(totalMinutes / 60) % 24;
        minutes = totalMinutes % 60;
    } else {
        const normalized = String(value).replace(/Z$/, '').split('.')[0];
        const parts = normalized.split(':');
        if (parts.length < 2) return normalized;
        hours = Number(parts[0]);
        minutes = Number(parts[1]);
    }

    if (!Number.isFinite(hours) || !Number.isFinite(minutes)) return String(value);
    const period = hours >= 12 ? 'PM' : 'AM';
    const displayHours = hours % 12 || 12;
    return `${displayHours}:${String(minutes).padStart(2, '0')} ${period}`;
}

get filteredInstitutions() {
    const search = this.institutionSearch.trim().toLowerCase();
    return this.institutions.filter((institution) => {
        const matchesSearch = !search
            || (institution.name && institution.name.toLowerCase().includes(search))
            || (institution.city && institution.city.toLowerCase().includes(search));
        const matchesType = this.institutionTypeFilter === 'All'
            || institution.institutionType === this.institutionTypeFilter;
        return matchesSearch && matchesType;
    });
}

get hasFilteredInstitutions() {
    return this.filteredInstitutions.length > 0;
}

get donationStatusOptions() {
    return [
        { label: 'All Statuses', value: 'All' },
        { label: 'Pledged', value: 'Pledged' },
        { label: 'Received', value: 'Received' },
        { label: 'Delivered', value: 'Delivered' },
        { label: 'Cancelled', value: 'Cancelled' }
    ];
}

get filteredDonations() {
    const search = this.donationSearch.trim().toLowerCase();
    return this.myDonations.filter((donation) => {
        const matchesSearch = !search
            || (donation.name && donation.name.toLowerCase().includes(search))
            || (donation.institutionName && donation.institutionName.toLowerCase().includes(search));
        const matchesStatus = this.donationStatusFilter === 'All'
            || donation.donationStatus === this.donationStatusFilter;
        return matchesSearch && matchesStatus;
    });
}

get hasFilteredDonations() {
    return this.filteredDonations.length > 0;
}

get foodDonationItems() {
    return this.myFoodDonations.map((donation) => ({
        ...donation,
        availableUntilLabel: this.formatFoodDate(donation.availableUntil),
        statusClass: 'food-status-badge ' + String(donation.status || '').toLowerCase()
    }));
}

get hasFoodDonations() {
    return this.foodDonationItems.length > 0;
}

formatFoodDate(value) {
    if (!value) return 'Not specified';
    const date = new Date(value);
    if (Number.isNaN(date.getTime())) return String(value);
    return date.toLocaleString([], {
        day: 'numeric',
        month: 'short',
        year: 'numeric',
        hour: 'numeric',
        minute: '2-digit'
    });
}

get foodCategoryOptions() {
    return [
        { label: 'Vegetarian', value: 'Vegetarian' },
        { label: 'Non-Vegetarian', value: 'Non-Vegetarian' },
        { label: 'Vegan', value: 'Vegan' },
        { label: 'Mixed', value: 'Mixed' }
    ];
}

get foodUnitOptions() {
    return [
        { label: 'Meals', value: 'Meals' },
        { label: 'Kg', value: 'Kg' },
        { label: 'Packets', value: 'Packets' },
        { label: 'Boxes', value: 'Boxes' }
    ];
}

get handoverModeOptions() {
    return [
        { label: 'Self Drop-off at Institution', value: 'Self Drop-off at Institution' },
        { label: 'Request Pickup (Large Surplus)', value: 'Request Pickup (Large Surplus)' }
    ];
}

get isPickupRequested() {
    return this.foodHandoverMode === 'Request Pickup (Large Surplus)';
}

handleNeedsSearch(event) {
    this.needsSearch = event.target.value;
}

handleNeedsCategory(event) {
    this.needsCategory = event.detail.value;
}

handleNeedsUrgency(event) {
    this.needsUrgency = event.detail.value;
}

handleNeedsSort(event) {
    this.needsSort = event.detail.value;
}

handleInstitutionSearch(event) {
    this.institutionSearch = event.target.value;
}

handleInstitutionType(event) {
    this.institutionTypeFilter = event.detail.value;
}

handleFoodInstitutionSearch(event) {
    this.foodInstitutionSearch = event.target.value;
}

handleFoodInstitutionCity(event) {
    this.foodInstitutionCity = event.target.value;
}

handleFoodInstitutionSelect(event) {
    const institution = this.institutions.find(
        (item) => item.recordId === event.currentTarget.dataset.recordId
    );
    if (!institution || institution.verificationStatus !== 'Verified' || institution.foodAvailability !== 'Active') {
        this.foodError = 'Please choose an institution that is verified and actively accepting food donations.';
        return;
    }
    this.selectedFoodInstitution = institution;
    this.foodInstitutionId = institution.recordId;
    this.foodError = '';
    this.foodMessage = '';
}

handleChangeFoodInstitution() {
    this.selectedFoodInstitution = null;
    this.foodInstitutionId = '';
    this.foodError = '';
}

handleDonationSearch(event) {
    this.donationSearch = event.target.value;
}

handleDonationStatus(event) {
    this.donationStatusFilter = event.detail.value;
}

handleDonateClick(event) {
    this.selectedNeedId = event.currentTarget.dataset.needId;
    this.selectedNeedName = event.currentTarget.dataset.needName;
    this.selectedNeedInstitution = event.currentTarget.dataset.needInstitution || '';
    this.selectedNeedUnit = event.currentTarget.dataset.needUnit || '';
    this.selectedNeedRemaining = event.currentTarget.dataset.needRemaining || '';
    this.donationQuantity = '';
    this.donationAmount = '';
    this.donationPaymentMethod = '';
    this.donationMessage = '';
    this.donationError = '';
    this.activeTab = 'donateForm';
}

handleQuantityChange(event) {
    this.donationQuantity = event.target.value;
}

handleDescriptionChange(event) {
    this.donationDescription = event.target.value;
}

handleDonationAmountChange(event) {
    this.donationAmount = event.target.value;
}

handlePaymentMethodChange(event) {
    this.donationPaymentMethod = event.target.value;
}

async handleDonationSubmit() {
    if (this.donationType === 'Goods' &&
        (!this.donationQuantity || Number(this.donationQuantity) <= 0)) {
        this.donationError = 'Enter a valid donation quantity.';
        return;
    }

    if (this.donationType === 'Goods' &&
        Number(this.donationQuantity) > Number(this.selectedNeedRemaining)) {
        this.donationError = 'Quantity exceeds the remaining requirement.';
        return;
    }

    if (this.donationType === 'Money' &&
        (!this.donationAmount || Number(this.donationAmount) <= 0)) {
        this.donationError = 'Enter a valid donation amount.';
        return;
    }

    if (this.donationType === 'Money' && !this.donationPaymentMethod) {
        this.donationError = 'Please select a payment method.';
        return;
    }

    this.isSubmitting = true;
    this.donationError = '';
    this.donationMessage = '';

    try {
        await submitDonation({
            request: {
                needId: this.selectedNeedId,
                quantity: this.donationType === 'Goods'
                    ? Number(this.donationQuantity)
                    : null,
                donationType: this.donationType,
                description: this.donationDescription,
                amount: this.donationType === 'Money'
                    ? Number(this.donationAmount)
                    : null,
                paymentMethod: this.donationType === 'Money'
                    ? this.donationPaymentMethod
                    : null
            }
        });

        this.donationMessage = this.donationType === 'Money'
            ? 'Donation recorded. Payment is pending confirmation.'
            : 'Your goods donation was submitted successfully!';
        this.donationQuantity = '';
        this.donationAmount = '';
        this.donationDescription = '';
        await this.refreshAfterDonation();
    } catch (error) {
        this.donationError = error.body?.message || 'Unable to submit your donation.';
    } finally {
        this.isSubmitting = false;
    }
}

handleCancelDonation() {
    this.activeTab = 'needs';
}

async handleCancelDonationRecord(event) {
    try {
        await cancelDonation({ donationId: event.currentTarget.dataset.recordId });
        await this.refreshAfterDonation();
    } catch (error) {
        this.myDonationsError = error.body?.message || 'Unable to cancel the donation.';
    }
}

async handleCancelFoodDonation(event) {
    try {
        await cancelFoodDonation({ donationId: event.currentTarget.dataset.recordId });
        await refreshApex(this.wiredMyFoodResult);
    } catch (error) {
        this.myFoodDonationsError = error.body?.message || 'Unable to cancel the food donation.';
    }
}

async refreshAfterDonation() {
    await Promise.all([
        refreshApex(this.wiredDashboardResult),
        refreshApex(this.wiredNeedsResult),
        refreshApex(this.wiredMyDonationsResult),
        refreshApex(this.wiredMyFoodResult),
        refreshApex(this.wiredNotificationsResult)
    ]);
}

handleFoodInstitution(event) {
    this.foodInstitutionId = event.detail.value;
}

handleFoodName(event) {
    this.foodName = event.target.value;
}

handleFoodCategory(event) {
    this.foodCategory = event.detail.value;
}

handleFoodQuantity(event) {
    this.foodQuantity = event.target.value;
}

handleFoodUnit(event) {
    this.foodUnit = event.detail.value;
}

handleFoodHandoverMode(event) {
    this.foodHandoverMode = event.detail.value;
    if (!this.isPickupRequested) {
        this.foodPickupAddress = '';
    }
}

handleFoodPickupAddress(event) {
    this.foodPickupAddress = event.target.value;
}

handleFoodAvailableUntil(event) {
    this.foodAvailableUntil = event.target.value;
}

handleFoodContactPhone(event) {
    this.foodContactPhone = event.target.value;
}

handleFoodDescription(event) {
    this.foodDescription = event.target.value;
}

async handleFoodSubmit() {
    this.foodError = '';
    this.foodMessage = '';

    if (!this.foodInstitutionId) {
        this.foodError = 'Please select a receiving institution.';
        return;
    }
    if (!this.foodName.trim()) {
        this.foodError = 'Enter a food item name.';
        return;
    }
    if (!this.foodQuantity || Number(this.foodQuantity) <= 0) {
        this.foodError = 'Enter a valid food quantity.';
        return;
    }
    if (this.isPickupRequested && !this.foodPickupAddress.trim()) {
        this.foodError = 'Enter a pickup address.';
        return;
    }
    if (!this.foodAvailableUntil) {
        this.foodError = 'Enter an available until date and time.';
        return;
    }

    this.foodSubmitting = true;
    const pickupAddress = this.isPickupRequested
        ? this.foodPickupAddress.trim()
        : 'Self Drop-off at Institution';

    try {
        await submitFoodDonation({
            request: {
                institutionId: this.foodInstitutionId,
                name: this.foodName,
                category: this.foodCategory,
                quantity: Number(this.foodQuantity),
                unit: this.foodUnit,
                pickupAddress,
                availableUntil: new Date(this.foodAvailableUntil).toISOString(),
                contactPhone: this.foodContactPhone,
                description: this.foodDescription
            }
        });

        this.foodMessage = 'Food donation submitted successfully.';
        this.foodError = '';
        this.foodName = '';
        this.foodQuantity = '';
        this.foodHandoverMode = 'Self Drop-off at Institution';
        this.foodPickupAddress = '';
        this.foodAvailableUntil = '';
        this.foodContactPhone = '';
        this.foodDescription = '';
        this.selectedFoodInstitution = null;
        this.foodInstitutionId = '';

        try {
            await Promise.all([
                refreshApex(this.wiredMyFoodResult),
                refreshApex(this.wiredNotificationsResult)
            ]);
        } catch (refreshError) {
            // The donation was already saved; a refresh failure must not
            // incorrectly report that submission failed.
            console.warn('Food donation saved, but refresh failed:', refreshError);
        }
    } catch (error) {
        console.error('Food donation submission failed:', error);
        this.foodError = this.messageFromError(
            error,
            'Unable to submit the food donation.'
        );
    } finally {
        this.foodSubmitting = false;
    }
}

messageFromError(error, fallback) {
    const bodyMessage = error?.body?.message;
    if (bodyMessage) return bodyMessage;

    if (Array.isArray(error?.body)) {
        const messages = error.body
            .map((item) => item?.message)
            .filter((message) => message);
        if (messages.length) return messages.join('; ');
    }

    return error?.message || fallback;
}

handleLogout() {
    window.location.assign('/secur/logout.jsp');
}

handleReturnToDashboard() {
    this.activeTab = 'dashboard';
}
}
