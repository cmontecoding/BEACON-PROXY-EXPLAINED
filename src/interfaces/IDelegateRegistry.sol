// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

interface IDelegateRegistry {
    /// @dev Returns the delegate for the msg.sender and a specific id.
    function delegation(address, bytes32) external view returns (address);

    /// @dev Sets a delegate for the msg.sender and a specific id.
    /// @dev The combination of msg.sender and the id can be seen as a unique key.
    /// @param _id Id for which the delegate should be set
    /// @param _delegate Address of the delegate
    function setDelegate(bytes32 _id, address _delegate) external;
    
    /// @dev Clears a delegate for the msg.sender and a specific id.
    /// @dev The combination of msg.sender and the id can be seen as a unique key.
    /// @param _id Id for which the delegate should be set
    function clearDelegate(bytes32 _id) external;
}
