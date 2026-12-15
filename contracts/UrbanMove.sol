// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.34;

/// @title UrbanMove Taxi Booking Smart Contract
/// @notice Holds each taxi fare until settlement, then pays the recorded beneficiary.
/// @dev Academic prototype for local Ganache test ETH only.
contract UrbanMove {
    enum BookingStatus {
        Requested,
        Accepted,
        InProgress,
        AwaitingReview,
        Disputed,
        Settled
    }

    struct Booking {
        address passenger;
        address driver;
        uint256 fareWei;
        BookingStatus status;
        uint256 deadline;
        address beneficiary;
        bool paid;
    }

    // Booking IDs start at 1. Zero is reserved for invalid references.
    mapping(uint256 => Booking) private bookings;
    uint256 public bookingCount;
    address public immutable reviewer;

    bool private payoutInProgress;

    // Short deadlines for local demonstrations.
    uint256 public constant ACCEPTANCE_TIMEOUT = 5 minutes;
    uint256 public constant PICKUP_TIMEOUT = 5 minutes;
    uint256 public constant JOURNEY_TIMEOUT = 10 minutes;
    uint256 public constant REVIEW_TIMEOUT = 5 minutes;
    uint256 public constant DISPUTE_TIMEOUT = 10 minutes;

    error InvalidReviewer();
    error UnknownBooking(uint256 bookingId);
    error InvalidDriver();
    error InvalidFare();
    error IncorrectDeposit(uint256 expected, uint256 received);
    error ReviewerCannotParticipate();
    error AlreadySettled();
    error NotAssignedDriver();
    error NotPassenger();
    error NotParticipant();
    error NotReviewer();
    error CancellationUnavailable(BookingStatus actual);
    error DisputeUnavailable(BookingStatus actual);
    error InvalidBookingStatus(BookingStatus expected, BookingStatus actual);
    error DeadlineExpired(uint256 deadline);

    error DeadlineNotReached(uint256 deadline);
    error AlreadyPaid(uint256 bookingId);
    error PayoutReentered();
    error TransferFailed(uint256 bookingId);

    event BookingCreated(
        uint256 indexed bookingId,
        address indexed passenger,
        address indexed driver,
        uint256 fareWei,
        uint256 deadline
    );

    event BookingAccepted(
        uint256 indexed bookingId,
        address indexed driver,
        uint256 pickupDeadline
    );

    event JourneyStarted(
        uint256 indexed bookingId,
        address indexed passenger,
        uint256 journeyDeadline
    );

    event CompletionReported(
        uint256 indexed bookingId,
        address indexed driver,
        uint256 reviewDeadline
    );

    event CompletionConfirmed(uint256 indexed bookingId, address indexed passenger);

    event BookingCancelled(uint256 indexed bookingId, address indexed cancelledBy);

    event DisputeOpened(
        uint256 indexed bookingId,
        address indexed passenger,
        uint256 decisionDeadline
    );

    event DisputeResolved(
        uint256 indexed bookingId,
        address indexed decidedBy,
        bool awardDriver
    );

    event FareCredited(
        uint256 indexed bookingId,
        address indexed beneficiary,
        uint256 fareWei
    );

    event BookingExpired(
        uint256 indexed bookingId,
        BookingStatus expiredStatus,
        uint256 deadline
    );

    event FarePaid(
        uint256 indexed bookingId,
        address indexed beneficiary,
        uint256 fareWei
    );

    constructor(address reviewerAddress) {
        if (reviewerAddress == address(0) || reviewerAddress == msg.sender) {
            revert InvalidReviewer();
        }

        reviewer = reviewerAddress;
    }

    // A receiving contract cannot trigger another payout during a transfer.
    modifier nonReentrantPayout() {
        if (payoutInProgress) {
            revert PayoutReentered();
        }
        payoutInProgress = true;
        _;
        payoutInProgress = false;
    }

    // An unused mapping entry would otherwise appear to be a Requested booking.
    modifier bookingExists(uint256 bookingId) {
        if (bookingId == 0 || bookingId > bookingCount) {
            revert UnknownBooking(bookingId);
        }
        _;
    }

    modifier onlyDriver(uint256 bookingId) {
        if (msg.sender != bookings[bookingId].driver) {
            revert NotAssignedDriver();
        }
        _;
    }

    modifier onlyPassenger(uint256 bookingId) {
        if (msg.sender != bookings[bookingId].passenger) {
            revert NotPassenger();
        }
        _;
    }

    modifier onlyParticipant(uint256 bookingId) {
        Booking storage booking = bookings[bookingId];
        if (msg.sender != booking.passenger && msg.sender != booking.driver) {
            revert NotParticipant();
        }
        _;
    }

    modifier onlyReviewer() {
        if (msg.sender != reviewer) {
            revert NotReviewer();
        }
        _;
    }

    modifier inStatus(uint256 bookingId, BookingStatus expected) {
        BookingStatus actual = bookings[bookingId].status;

        if (actual != expected) {
            revert InvalidBookingStatus(expected, actual);
        }
        _;
    }

    modifier beforeDeadline(uint256 bookingId) {
        uint256 deadline = bookings[bookingId].deadline;

        if (bookings[bookingId].status == BookingStatus.Settled) {
            revert AlreadySettled();
        }
        if (block.timestamp >= deadline) {
            revert DeadlineExpired(deadline);
        }
        _;
    }

    /// @notice Creates a booking funded by the passenger.
    /// @param driver Address of the intended taxi driver.
    /// @param fareWei Proposed fare in Wei, which must match the attached payment.
    /// @return bookingId Unique identifier for the booking.
    function createBooking(
        address driver,
        uint256 fareWei
    ) external payable returns (uint256 bookingId) {
        if (msg.sender == reviewer || driver == reviewer) {
            revert ReviewerCannotParticipate();
        }

        if (driver == address(0) || driver == msg.sender) {
            revert InvalidDriver();
        }

        if (fareWei == 0) {
            revert InvalidFare();
        }

        if (msg.value != fareWei) {
            revert IncorrectDeposit(fareWei, msg.value);
        }

        bookingId = ++bookingCount;
        uint256 deadline = block.timestamp + ACCEPTANCE_TIMEOUT;

        bookings[bookingId] = Booking({
            passenger: msg.sender,
            driver: driver,
            fareWei: fareWei,
            status: BookingStatus.Requested,
            deadline: deadline,
            beneficiary: address(0),
            paid: false
        });

        emit BookingCreated(bookingId, msg.sender, driver, fareWei, deadline);
    }

    /// @notice Allows the assigned driver to accept the proposed fare.
    /// @param bookingId Identifier of the requested booking.
    function acceptBooking(uint256 bookingId)
        external
        bookingExists(bookingId)
        onlyDriver(bookingId)
        inStatus(bookingId, BookingStatus.Requested)
        beforeDeadline(bookingId)
    {
        Booking storage booking = bookings[bookingId];

        booking.status = BookingStatus.Accepted;
        booking.deadline = block.timestamp + PICKUP_TIMEOUT;

        emit BookingAccepted(bookingId, msg.sender, booking.deadline);
    }

    /// @notice Allows the passenger to confirm pickup and start the journey.
    /// @param bookingId Identifier of the accepted booking.
    function startJourney(uint256 bookingId)
        external
        bookingExists(bookingId)
        onlyPassenger(bookingId)
        inStatus(bookingId, BookingStatus.Accepted)
        beforeDeadline(bookingId)
    {
        Booking storage booking = bookings[bookingId];

        booking.status = BookingStatus.InProgress;
        booking.deadline = block.timestamp + JOURNEY_TIMEOUT;

        emit JourneyStarted(bookingId, msg.sender, booking.deadline);
    }

    /// @notice The assigned driver reports completion and opens the review window.
    function reportCompletion(uint256 bookingId)
        external
        bookingExists(bookingId)
        onlyDriver(bookingId)
        inStatus(bookingId, BookingStatus.InProgress)
        beforeDeadline(bookingId)
    {
        Booking storage booking = bookings[bookingId];

        booking.status = BookingStatus.AwaitingReview;
        booking.deadline = block.timestamp + REVIEW_TIMEOUT;

        emit CompletionReported(bookingId, msg.sender, booking.deadline);
    }

    /// @notice The passenger confirms completion and awards the fare to the driver.
    /// @dev This records an entitlement. The ETH transfer is a separate step.
    function confirmCompletion(uint256 bookingId)
        external
        bookingExists(bookingId)
        onlyPassenger(bookingId)
        inStatus(bookingId, BookingStatus.AwaitingReview)
        beforeDeadline(bookingId)
    {
        emit CompletionConfirmed(bookingId, msg.sender);
        _settle({bookingId: bookingId, awardDriver: true});
    }

    /// @notice Either party may cancel before pickup. The passenger gets the full credit.
    function cancelBooking(uint256 bookingId)
        external
        bookingExists(bookingId)
        onlyParticipant(bookingId)
        beforeDeadline(bookingId)
    {
        BookingStatus status = bookings[bookingId].status;
        if (status != BookingStatus.Requested && status != BookingStatus.Accepted) {
            revert CancellationUnavailable(status);
        }

        emit BookingCancelled(bookingId, msg.sender);
        _settle({bookingId: bookingId, awardDriver: false});
    }

    /// @notice The passenger may dispute an active journey or a completion claim.
    /// @dev Keep sensitive evidence off-chain. A dispute replaces the previous deadline.
    function openDispute(uint256 bookingId)
        external
        bookingExists(bookingId)
        onlyPassenger(bookingId)
        beforeDeadline(bookingId)
    {
        Booking storage booking = bookings[bookingId];
        if (
            booking.status != BookingStatus.InProgress &&
            booking.status != BookingStatus.AwaitingReview
        ) {
            revert DisputeUnavailable(booking.status);
        }

        booking.status = BookingStatus.Disputed;
        booking.deadline = block.timestamp + DISPUTE_TIMEOUT;

        emit DisputeOpened(bookingId, msg.sender, booking.deadline);
    }

    /// @notice The reviewer awards the disputed fare to one of the recorded parties.
    /// @param bookingId Identifier of the disputed booking.
    /// @param awardDriver True credits the driver. False credits the passenger.
    function resolveDispute(uint256 bookingId, bool awardDriver)
        external
        bookingExists(bookingId)
        onlyReviewer
        inStatus(bookingId, BookingStatus.Disputed)
        beforeDeadline(bookingId)
    {
        emit DisputeResolved(bookingId, msg.sender, awardDriver);
        _settle(bookingId, awardDriver);
    }

    /// @notice Anyone can apply the deadline rule. The caller cannot choose the payee.
    /// @dev At the deadline the normal action window closes and expiry becomes valid.
    function finaliseExpired(uint256 bookingId) external bookingExists(bookingId) {
        Booking storage booking = bookings[bookingId];
        BookingStatus expiredStatus = booking.status;

        if (expiredStatus == BookingStatus.Settled) {
            revert AlreadySettled();
        }
        if (block.timestamp < booking.deadline) {
            revert DeadlineNotReached(booking.deadline);
        }

        // Only an unchallenged completion report credits the driver on expiry.
        // Requested, Accepted, InProgress and Disputed default to the passenger.
        bool awardDriver = expiredStatus == BookingStatus.AwaitingReview;
        emit BookingExpired(bookingId, expiredStatus, booking.deadline);
        _settle(bookingId, awardDriver);
    }

    /// @notice Send one settled fare to its fixed beneficiary. Anyone can trigger it.
    /// @dev A failed transfer reverts the paid flag and lock, allowing a later retry.
    function payOut(uint256 bookingId)
        external
        bookingExists(bookingId)
        inStatus(bookingId, BookingStatus.Settled)
        nonReentrantPayout
    {
        Booking storage booking = bookings[bookingId];
        if (booking.paid) {
            revert AlreadyPaid(bookingId);
        }

        address payable recipient = payable(booking.beneficiary);
        uint256 amount = booking.fareWei;
        booking.paid = true;

        (bool success, ) = recipient.call{value: amount}("");
        if (!success) {
            revert TransferFailed(bookingId);
        }

        emit FarePaid(bookingId, recipient, amount);
    }

    /// @dev Only the two recorded parties can be credited. Callers check authorisation.
    function _settle(uint256 bookingId, bool awardDriver) private {
        Booking storage booking = bookings[bookingId];

        if (booking.status == BookingStatus.Settled) {
            revert AlreadySettled();
        }

        booking.beneficiary = awardDriver ? booking.driver : booking.passenger;
        booking.status = BookingStatus.Settled;
        booking.deadline = 0;

        // Leave paid false until the beneficiary actually receives the fare.
        emit FareCredited(bookingId, booking.beneficiary, booking.fareWei);
    }

    /// @notice Total Wei held, including settled fares awaiting payout.
    function getContractBalance() external view returns (uint256) {
        return address(this).balance;
    }

    /// @notice Returns a copy of an existing booking.
    /// @param bookingId Identifier of the booking.
    function getBooking(uint256 bookingId)
        external
        view
        bookingExists(bookingId)
        returns (Booking memory)
    {
        return bookings[bookingId];
    }
}
