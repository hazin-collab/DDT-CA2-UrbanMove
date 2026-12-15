// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.34;

/// @title UrbanMove taxi booking prototype
/// @notice Step 4.4 defines the booking record and reviewer. No fares are accepted yet.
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

    // The mapping key is the booking ID. Valid IDs will start at 1.
    mapping(uint256 => Booking) private bookings;

    uint256 public bookingCount;

    address public immutable reviewer;

    // Short acceptance window for local demonstration
    uint256 public constant ACCEPTANCE_TIMEOUT = 5 minutes;

    error InvalidReviewer();
    error UnknownBooking(uint256 bookingId);

    error InvalidDriver();
    error InvalidFare();
    error IncorrectDeposit(uint256 expected, uint256 received);
    error ReviewerCannotParticipate();

    // Records a successfully created and funded booking
    event BookingCreated(
    uint256 indexed bookingId,
    address indexed passenger,
    address indexed driver,
    uint256 fareWei,
    uint256 deadline
    );

    constructor(address reviewerAddress) {

        if (reviewerAddress == address(0) ||
            reviewerAddress == msg.sender) {
            revert InvalidReviewer();
        }

        reviewer = reviewerAddress;
    }


    /// @notice Creates a funded taxi booking.
    /// @param driver Address of the intended taxi driver.
    /// @param fareWei Proposed fare denominated in Wei.
    /// @return bookingId Unique identifier for the booking.
    function createBooking(
    address driver,
    uint256 fareWei
    ) external payable returns (uint256 bookingId) {

    // Prevent the reviewer from participating in a booking
    if (msg.sender == reviewer || driver == reviewer) {
        revert ReviewerCannotParticipate();
    }

    // Validate the assigned driver
    if (driver == address(0) || driver == msg.sender) {
        revert InvalidDriver();
    }

    // Reject a zero-value fare
    if (fareWei == 0) {
        revert InvalidFare();
    }

    // Require the exact proposed fare
    if (msg.value != fareWei) {
        revert IncorrectDeposit(fareWei, msg.value);
    }

    // Generate a unique booking identifier
    bookingId = ++bookingCount;

    // Calculate the acceptance deadline
    uint256 deadline = block.timestamp + ACCEPTANCE_TIMEOUT;

    // Store the funded booking
    bookings[bookingId] = Booking({
        passenger: msg.sender,
        driver: driver,
        fareWei: fareWei,
        status: BookingStatus.Requested,
        deadline: deadline,
        beneficiary: address(0),
        paid: false
    });

    // Record the successful booking
    emit BookingCreated(
        bookingId,
        msg.sender,
        driver,
        fareWei,
        deadline
    );
    }

    /// @notice An unused mapping entry would otherwise look like a Requested booking.
    function getBooking(uint256 bookingId)
        external
        view
        returns (Booking memory)
    {
        if (bookingId == 0 || bookingId > bookingCount) {
            revert UnknownBooking(bookingId);
        }

        return bookings[bookingId];
    }
}