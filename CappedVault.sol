// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title CappedVault
/// @notice Accounting vault with a global deposit cap and per-user limits.
/// @dev Amounts are accounting units tracked by the contract; no native asset is transferred.
interface ICappedVault {
    function cap() external view returns (uint256);
    function deposit(uint256 amount) external;
    function deposits(address user) external view returns (uint256);
}

/// @notice Small library for saturating subtraction used by remaining helpers.
library VaultMath {
    /// @notice Returns a - b, or zero when b exceeds a.
    function saturatingSub(uint256 a, uint256 b) internal pure returns (uint256) {
        if (b >= a) {
            return 0;
        }
        return a - b;
    }
}

/// @notice Stores accounting deposits and enforces global and per-user ceilings.
contract CappedVault is ICappedVault {
    using VaultMath for uint256;

    /// @notice Maximum total accounting units accepted by the vault.
    uint256 public override cap;

    /// @notice Maximum accounting units accepted for a single user.
    uint256 public perUserLimit;

    /// @notice Total accounting units currently held by the vault.
    uint256 public totalDeposits;

    /// @notice Admin allowed to update limits and pause deposits.
    address public admin;

    /// @notice Whether new deposits are accepted.
    bool public paused;

    /// @notice Accounting balance for each user.
    mapping(address => uint256) public override deposits;

    /// @notice Emitted when a user deposits accounting units.
    event Deposited(address indexed user, uint256 amount, uint256 userTotal, uint256 globalTotal);

    /// @notice Emitted when a user withdraws accounting units.
    event Withdrawn(address indexed user, uint256 amount, uint256 userTotal, uint256 globalTotal);

    /// @notice Emitted when the global cap changes.
    event CapUpdated(uint256 previousCap, uint256 newCap);

    /// @notice Emitted when the per-user limit changes.
    event PerUserLimitUpdated(uint256 previousLimit, uint256 newLimit);

    /// @notice Emitted when the pause state changes.
    event PausedSet(bool paused);

    /// @notice Emitted when the admin role changes.
    event AdminUpdated(address indexed previousAdmin, address indexed newAdmin);

    error ZeroAmount();
    error ZeroAddress();
    error CapExceeded(uint256 requested, uint256 available);
    error UserLimitExceeded(uint256 requested, uint256 available);
    error InsufficientBalance(uint256 requested, uint256 available);
    error DepositsPaused();
    error NotAdmin(address caller);
    error InvalidCap(uint256 proposed, uint256 totalDeposits);
    error InvalidUserLimit(uint256 proposed, uint256 cap);
    error BatchLengthMismatch();
    error EmptyBatch();

    modifier onlyAdmin() {
        if (msg.sender != admin) {
            revert NotAdmin(msg.sender);
        }
        _;
    }

    modifier whenNotPaused() {
        if (paused) {
            revert DepositsPaused();
        }
        _;
    }

    /// @notice Deploys the vault with initial global and per-user ceilings.
    /// @param initialCap Maximum total accounting units.
    /// @param initialPerUserLimit Maximum accounting units for one user.
    constructor(uint256 initialCap, uint256 initialPerUserLimit) {
        if (initialCap == 0) {
            revert InvalidCap(initialCap, 0);
        }
        if (initialPerUserLimit == 0 || initialPerUserLimit > initialCap) {
            revert InvalidUserLimit(initialPerUserLimit, initialCap);
        }
        admin = msg.sender;
        cap = initialCap;
        perUserLimit = initialPerUserLimit;
        emit AdminUpdated(address(0), msg.sender);
        emit CapUpdated(0, initialCap);
        emit PerUserLimitUpdated(0, initialPerUserLimit);
    }

    /// @notice Deposits accounting units for the caller.
    /// @param amount Units to deposit.
    function deposit(uint256 amount) external override whenNotPaused {
        _deposit(msg.sender, amount);
    }

    /// @notice Deposits accounting units for a user; restricted to the admin.
    /// @param user Account receiving the accounting balance.
    /// @param amount Units to deposit.
    function depositFor(address user, uint256 amount) external onlyAdmin whenNotPaused {
        if (user == address(0)) {
            revert ZeroAddress();
        }
        _deposit(user, amount);
    }

    /// @notice Deposits for several users in one transaction; restricted to the admin.
    /// @param users Accounts receiving accounting balances.
    /// @param amounts Units to deposit for each account.
    function depositBatch(address[] calldata users, uint256[] calldata amounts) external onlyAdmin whenNotPaused {
        uint256 length = users.length;
        if (length == 0) {
            revert EmptyBatch();
        }
        if (length != amounts.length) {
            revert BatchLengthMismatch();
        }
        for (uint256 i = 0; i < length; ++i) {
            if (users[i] == address(0)) {
                revert ZeroAddress();
            }
            _deposit(users[i], amounts[i]);
        }
    }

    /// @notice Withdraws accounting units for the caller.
    /// @param amount Units to withdraw.
    function withdraw(uint256 amount) external {
        if (amount == 0) {
            revert ZeroAmount();
        }
        uint256 balance = deposits[msg.sender];
        if (amount > balance) {
            revert InsufficientBalance(amount, balance);
        }
        unchecked {
            deposits[msg.sender] = balance - amount;
            totalDeposits -= amount;
        }
        emit Withdrawn(msg.sender, amount, deposits[msg.sender], totalDeposits);
    }

    /// @notice Updates the global cap; cannot be below current total deposits or the per-user limit.
    /// @param newCap Proposed global cap.
    function setCap(uint256 newCap) external onlyAdmin {
        if (newCap < totalDeposits || newCap < perUserLimit) {
            revert InvalidCap(newCap, totalDeposits);
        }
        uint256 previous = cap;
        cap = newCap;
        emit CapUpdated(previous, newCap);
    }

    /// @notice Updates the per-user limit; cannot exceed the global cap.
    /// @param newLimit Proposed per-user limit.
    function setPerUserLimit(uint256 newLimit) external onlyAdmin {
        if (newLimit == 0 || newLimit > cap) {
            revert InvalidUserLimit(newLimit, cap);
        }
        uint256 previous = perUserLimit;
        perUserLimit = newLimit;
        emit PerUserLimitUpdated(previous, newLimit);
    }

    /// @notice Pauses or resumes new deposits.
    /// @param newPaused True to block deposits.
    function setPaused(bool newPaused) external onlyAdmin {
        paused = newPaused;
        emit PausedSet(newPaused);
    }

    /// @notice Transfers the admin role.
    /// @param newAdmin Address receiving admin rights.
    function setAdmin(address newAdmin) external onlyAdmin {
        if (newAdmin == address(0)) {
            revert ZeroAddress();
        }
        address previous = admin;
        admin = newAdmin;
        emit AdminUpdated(previous, newAdmin);
    }

    /// @notice Returns the remaining global deposit capacity.
    function remainingGlobal() external view returns (uint256) {
        return cap.saturatingSub(totalDeposits);
    }

    /// @notice Returns the remaining deposit capacity for a user.
    /// @param user Account to inspect.
    function remainingFor(address user) external view returns (uint256) {
        uint256 userRemaining = perUserLimit.saturatingSub(deposits[user]);
        uint256 globalRemaining = cap.saturatingSub(totalDeposits);
        return userRemaining < globalRemaining ? userRemaining : globalRemaining;
    }

    /// @notice Previews whether a deposit would be accepted.
    /// @param user Account to inspect.
    /// @param amount Units proposed for deposit.
    /// @return ok True when the deposit would pass all checks.
    /// @return available Capacity available to the user at the current state.
    function previewDeposit(address user, uint256 amount) external view returns (bool ok, uint256 available) {
        uint256 userRemaining = perUserLimit.saturatingSub(deposits[user]);
        uint256 globalRemaining = cap.saturatingSub(totalDeposits);
        available = userRemaining < globalRemaining ? userRemaining : globalRemaining;
        ok = !paused && amount > 0 && amount <= available;
    }

    /// @notice Returns the configured ceilings and current totals.
    function limits() external view returns (uint256 globalCap, uint256 userCap, uint256 total) {
        return (cap, perUserLimit, totalDeposits);
    }

    /// @dev Shared deposit validation and accounting.
    function _deposit(address user, uint256 amount) internal {
        if (amount == 0) {
            revert ZeroAmount();
        }
        uint256 globalAvailable = cap.saturatingSub(totalDeposits);
        if (amount > globalAvailable) {
            revert CapExceeded(amount, globalAvailable);
        }
        uint256 userAvailable = perUserLimit.saturatingSub(deposits[user]);
        if (amount > userAvailable) {
            revert UserLimitExceeded(amount, userAvailable);
        }
        unchecked {
            deposits[user] += amount;
            totalDeposits += amount;
        }
        emit Deposited(user, amount, deposits[user], totalDeposits);
    }
}
