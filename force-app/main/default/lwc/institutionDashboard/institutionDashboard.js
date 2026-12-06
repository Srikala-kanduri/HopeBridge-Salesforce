import { LightningElement, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import getInstitutionDashboard from '@salesforce/apex/HopeBridgeDashBoardController.getInstitutionDashboard';
import getInstitutionNeeds from '@salesforce/apex/HopeBridgeDashBoardController.getInstitutionNeeds';
import createDonationNeed from '@salesforce/apex/HopeBridgeDashBoardController.createDonationNeed';
import updateDonationNeed from '@salesforce/apex/HopeBridgeDashBoardController.updateDonationNeed';
import closeDonationNeed from '@salesforce/apex/HopeBridgeDashBoardController.closeDonationNeed';
import getInstitutionDonations from '@salesforce/apex/HopeBridgeDashBoardController.getInstitutionDonations';
import updateDonationStatus from '@salesforce/apex/HopeBridgeDashBoardController.updateDonationStatus';
import getInstitutionFoodDonations from '@salesforce/apex/HopeBridgeDashBoardController.getInstitutionFoodDonations';
import updateFoodDonationStatus from '@salesforce/apex/HopeBridgeDashBoardController.updateFoodDonationStatus';
import updateInstitutionProfile from '@salesforce/apex/HopeBridgeDashBoardController.updateInstitutionProfile';
import getInstitutionNotifications from '@salesforce/apex/HopeBridgeDashBoardController.getInstitutionNotifications';

export default class InstitutionDashboard extends LightningElement {
    institutionName = 'Institution';
    dashboardData;
    errorMessage;
    isLoading = true;
    activeTab = 'overview';
    needs = [];
    donations = [];
    foodDonations = [];
    notifications = [];
    showNeedModal = false;
    isEditingNeed = false;
    isSaving = false;
    previousTab = 'overview';
    needForm = this.emptyNeedForm();
    profileForm = {};
    wiredDashboardResult;

    @wire(getInstitutionDashboard)
    wiredDashboard(result) {
        this.wiredDashboardResult = result;
        const { data, error } = result;
        this.isLoading = false;
        if (data) {
            this.dashboardData = data;
            this.institutionName = data.institutionName || 'Institution';
            this.profileForm = this.profileFromData(data);
            this.errorMessage = undefined;
        } else if (error) {
            this.dashboardData = undefined;
            this.errorMessage = this.messageFromError(error, 'Unable to load institution dashboard.');
        }
    }

    get institutionInitial() { return this.institutionName ? this.institutionName.charAt(0).toUpperCase() : 'I'; }
    get verificationStatus() { return this.dashboardData?.verificationStatus || 'Pending'; }
    get isVerified() { return this.verificationStatus === 'Verified'; }
    get verificationBannerClass() { return this.verificationStatus === 'Rejected' ? 'status-banner rejected' : 'status-banner'; }
    get verificationMessage() {
        if (this.verificationStatus === 'Rejected') {
            return 'Your institution verification was rejected. Publishing needs and receiving donations remain locked until Admin approval.';
        }
        return 'Your institution is awaiting Admin verification. Publishing needs and receiving donations are locked until approval.';
    }
    get statistics() {
        const data = this.dashboardData || {};
        return [
            { label: 'Active Needs', value: data.activeNeeds ?? 0, icon: '♡' },
            { label: 'Donations Received', value: data.donationsReceived ?? 0, icon: '↓' },
            { label: 'Pending Donations', value: data.pendingDonations ?? 0, icon: '◷' },
            { label: 'Fulfilled Needs', value: data.fulfilledNeeds ?? 0, icon: '✓' }
        ];
    }
    get isOverview() { return this.activeTab === 'overview'; }
    get isNeeds() { return this.activeTab === 'needs'; }
    get isDonations() { return this.activeTab === 'donations'; }
    get isFood() { return this.activeTab === 'food'; }
    get isAvailability() { return this.activeTab === 'availability'; }
    get isNotifications() { return this.activeTab === 'notifications'; }
    get isProfile() { return this.activeTab === 'profile'; }
    get navItems() {
        return [
            { label: 'Dashboard Overview', tab: 'overview', className: this.navClass('overview') },
            { label: 'My Needs / Publish Need', tab: 'needs', className: this.navClass('needs') },
            { label: 'Incoming Donations', tab: 'donations', className: this.navClass('donations') },
            { label: 'Food Pickups', tab: 'food', className: this.navClass('food') },
            { label: 'Availability', tab: 'availability', className: this.navClass('availability') },
            { label: 'Notifications', tab: 'notifications', className: this.navClass('notifications') },
            { label: 'Institution Profile', tab: 'profile', className: this.navClass('profile') }
        ];
    }
    get recentDonations() { return this.dashboardData?.recentInstitutionDonations || []; }
    get institutionNeeds() { return this.needs.length ? this.needs : (this.dashboardData?.institutionNeeds || []); }
    get hasRecentDonations() { return this.recentDonations.length > 0; }
    get hasInstitutionNeeds() { return this.institutionNeeds.length > 0; }
    get hasDonations() { return this.donations.length > 0; }
    get institutionDonationItems() {
        return this.donations.map((item) => ({
            ...item,
            actionsDisabled: this.receivingActionsDisabled
                || item.status === 'Cancelled'
                || item.status === 'Received'
                || item.deliveryStatus === 'Delivered'
        }));
    }
    get hasFoodDonations() { return this.foodDonations.length > 0; }
    get institutionFoodDonationItems() {
        return this.foodDonations.map((item) => ({
            ...item,
            actionsDisabled: this.receivingActionsDisabled
                || item.status === 'Collected'
                || item.status === 'Cancelled'
                || item.status === 'Expired'
        }));
    }
    get hasNotifications() { return this.notifications.length > 0; }
    get needsCreateDisabled() { return !this.isVerified || this.isSaving; }
    get receivingActionsDisabled() { return !this.isVerified || this.isSaving; }
    get hasActiveHours() {
        return Boolean(this.profileForm.activeHoursStart && this.profileForm.activeHoursEnd);
    }
    get modalTitle() { return this.isEditingNeed ? 'Edit Need' : 'Publish a Need'; }
    get saveNeedLabel() { return this.isEditingNeed ? 'Save Changes' : 'Publish Need'; }
    get availabilityLabel() { return this.profileForm.foodDonationAvailability === 'Active' ? 'Active' : 'Paused'; }
    get categoryOptions() {
        return [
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
    get unitOptions() {
        return [
            { label: '--None--', value: '' },
            { label: 'Pieces', value: 'Pieces' },
            { label: 'Kg', value: 'Kg' },
            { label: 'Litres', value: 'Litres' },
            { label: 'Packs', value: 'Packs' },
            { label: 'Boxes', value: 'Boxes' },
            { label: 'Sets', value: 'Sets' },
            { label: 'Other', value: 'Other' }
        ];
    }
    get urgencyOptions() {
        return [
            { label: '--None--', value: '' },
            { label: 'Low', value: 'Low' },
            { label: 'Medium', value: 'Medium' },
            { label: 'High', value: 'High' },
            { label: 'Critical', value: 'Critical' }
        ];
    }

    navClass(tab) { return 'nav-item' + (this.activeTab === tab ? ' active' : ''); }

    async handleNavigation(event) {
        event.preventDefault();
        const nextTab = event.currentTarget.dataset.tab;
        if (nextTab !== this.activeTab) {
            this.previousTab = this.activeTab;
            this.activeTab = nextTab;
        }
        try {
            if (this.activeTab === 'needs' && !this.needs.length) this.needs = await getInstitutionNeeds();
            if (this.activeTab === 'donations' && !this.donations.length) this.donations = await getInstitutionDonations();
            if (this.activeTab === 'food' && !this.foodDonations.length) this.foodDonations = await getInstitutionFoodDonations();
            if (this.activeTab === 'notifications') this.notifications = await getInstitutionNotifications();
        } catch (error) {
            this.toast('Error', this.messageFromError(error, 'Unable to load this section.'), 'error');
        }
    }
    handleBack() {
        const currentTab = this.activeTab;
        this.activeTab = this.previousTab || 'overview';
        this.previousTab = currentTab;
    }
    handleLogout() { window.location.assign('/secur/logout.jsp'); }
    handleCreateNeed() {
        if (!this.isVerified) {
            this.toast('Verification required', this.verificationMessage, 'warning');
            return;
        }
        this.isEditingNeed = false;
        this.needForm = this.emptyNeedForm();
        this.showNeedModal = true;
    }
    handleEditNeed(event) {
        const need = this.institutionNeeds.find((item) => item.recordId === event.currentTarget.dataset.id);
        if (!need) return;
        this.isEditingNeed = true;
        this.needForm = {
            needId: need.recordId, name: need.name, category: need.category,
            quantity: need.quantity || need.remainingQuantity, unit: need.unit, urgency: need.urgency,
            neededBy: need.neededBy, description: need.description, status: need.status
        };
        this.showNeedModal = true;
    }
    async handleCloseNeed(event) {
        this.isSaving = true;
        try {
            await closeDonationNeed({ needId: event.currentTarget.dataset.id });
            this.toast('Need closed', 'The need is no longer available to donors.', 'success');
            this.needs = await getInstitutionNeeds();
        } catch (error) {
            this.toast('Error', this.messageFromError(error, 'Unable to close the need.'), 'error');
        } finally { this.isSaving = false; }
    }
    handleNeedInput(event) {
        const value = event.detail?.value ?? event.target.value;
        this.needForm = { ...this.needForm, [event.target.name]: value };
    }
    closeNeedModal() { this.showNeedModal = false; }
    async saveNeed() {
        this.isSaving = true;
        try {
            if (this.isEditingNeed) {
                await updateDonationNeed({ request: this.needForm });
                this.toast('Need updated', 'Your need was updated successfully.', 'success');
            } else {
                await createDonationNeed({ request: this.needForm });
                this.toast('Need published', 'Your need is now available to donors.', 'success');
            }
            this.showNeedModal = false;
            this.needs = await getInstitutionNeeds();
            await refreshApex(this.wiredDashboardResult);
        } catch (error) {
            this.toast('Error', this.messageFromError(error, 'Unable to save the need.'), 'error');
        } finally { this.isSaving = false; }
    }
    async handleDonationAction(event) {
        const action = event.currentTarget.dataset.action;
        try {
            await updateDonationStatus({
                donationId: event.currentTarget.dataset.id,
                donationStatus: action === 'acknowledge' ? 'Accepted' : (action === 'deliver' ? 'Received' : undefined),
                deliveryStatus: action === 'deliver' ? 'Delivered' : undefined
            });
            this.toast('Donation updated', 'The donation status was updated.', 'success');
            this.donations = await getInstitutionDonations();
            await refreshApex(this.wiredDashboardResult);
        } catch (error) {
            this.toast('Error', this.messageFromError(error, 'Unable to update the donation.'), 'error');
        }
    }
    async handleFoodAction(event) {
        try {
            await updateFoodDonationStatus({ donationId: event.currentTarget.dataset.id, status: event.currentTarget.dataset.status });
            this.toast('Food pickup updated', 'The food donation status was updated.', 'success');
            this.foodDonations = await getInstitutionFoodDonations();
            await refreshApex(this.wiredDashboardResult);
        } catch (error) {
            this.toast('Error', this.messageFromError(error, 'Unable to update the food pickup.'), 'error');
        }
    }
    handleProfileInput(event) { this.profileForm = { ...this.profileForm, [event.target.name]: event.target.value }; }
    async saveProfile() {
        const savedProfile = { ...this.profileForm };
        this.isSaving = true;
        try {
            await updateInstitutionProfile({ request: this.profileForm });
            this.profileForm = savedProfile;
            this.toast('Profile saved', 'Your operational profile details were updated.', 'success');
            await refreshApex(this.wiredDashboardResult);
        } catch (error) {
            this.toast('Error', this.messageFromError(error, 'Unable to save the profile.'), 'error');
        } finally {
            this.isSaving = false;
        }
    }
    emptyNeedForm() {
        return { needId: undefined, name: '', category: '', quantity: undefined, unit: '', urgency: '', neededBy: undefined, description: '', status: 'Open' };
    }
    profileFromData(data) {
        return {
            phone: data.phone || '', description: data.description || '',
            foodDonationAvailability: data.foodDonationAvailability || 'Active',
            activeHoursStart: this.normalizeTimeValue(data.activeHoursStart),
            activeHoursEnd: this.normalizeTimeValue(data.activeHoursEnd)
        };
    }
    normalizeTimeValue(value) {
        if (!value) return '';
        const normalized = String(value).replace(/Z$/, '').split('.')[0];
        return normalized.length >= 5 ? normalized.slice(0, 5) : normalized;
    }
    messageFromError(error, fallback) { return error?.body?.message || error?.message || fallback; }
    toast(title, message, variant) { this.dispatchEvent(new ShowToastEvent({ title, message, variant })); }
}
