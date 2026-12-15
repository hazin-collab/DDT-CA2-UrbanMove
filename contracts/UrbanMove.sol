// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.30;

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

    error InvalidReviewer();
    error UnknownBooking(uint256 bookingId);

    constructor(address reviewerAddress) {

        if (reviewerAddress == address(0) ||
            reviewerAddress == msg.sender) {
            revert InvalidReviewer();
        }

        reviewer = reviewerAddress;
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