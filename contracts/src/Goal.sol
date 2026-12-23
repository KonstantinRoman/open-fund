//SPDX-License-Identifier: MIT
pragma solidity ^0.8.34;

contract Goal {
    enum Status { Active, Completed, Closed }
    enum EffectiveStatus { Active, Failed, Reached, Completed, Closed }

    string public title;           // или description — как ты назвал в заметке
    uint256 public targetAmount;
    uint256 public currentAmount;
    uint256 public deadline;
    address public owner;
    Status public status;

    mapping(address => uint256) public contributions;

    event Deposited(address indexed contributor, uint256 amount);
    event Withdrawn(address indexed owner, uint256 amount);
    event Refunded(address indexed contributor, uint256 amount);

    constructor(
        string memory _title,
        uint256 _targetAmount,
        uint256 _deadline,
        address _owner
    ) {
        require(_targetAmount > 0, "Target must be > 0");
        require(_deadline > block.timestamp, "Deadline in past");
        require(_owner != address(0), "Zero owner");

        title = _title;
        targetAmount = _targetAmount;
        deadline = _deadline;
        owner = _owner;
        status = Status.Active;
    }

    function deposit() external payable {
        require(status == Status.Active, "Not active");
        require(block.timestamp < deadline, "Deadline passed");
        require(msg.value > 0, "Zero deposit");

        contributions[msg.sender] += msg.value;
        currentAmount += msg.value;
        emit Deposited(msg.sender, msg.value);

        if (currentAmount >= targetAmount) {
            status = Status.Completed;
        }
    }

    function withdraw() external {
        require(msg.sender == owner, "Not owner");
        require(status == Status.Completed, "Not completed");
        require(block.timestamp >= deadline, "Deadline not passed");

        uint256 amount = currentAmount;
        currentAmount = 0;
        status = Status.Closed;

        (bool ok, ) = owner.call{value: amount}("");
        require(ok, "Failed");
        emit Withdrawn(owner, amount);
    }

    function refund() external {
        require(block.timestamp >= deadline, "Too early");
        require(status == Status.Active, "Not refundable");

        uint256 amount = contributions[msg.sender];
        require(amount > 0, "No contribution");

        contributions[msg.sender] = 0;
        currentAmount -= amount;

        (bool ok, ) = msg.sender.call{value: amount}("");
        require(ok, "Failed");
        emit Refunded(msg.sender, amount);
    }

    // ---------- View-хелперы для фронта ----------

    function getEffectiveStatus() public view returns (EffectiveStatus) {
        if (status == Status.Closed) return EffectiveStatus.Closed;
        if (status == Status.Active) {
            return block.timestamp >= deadline ? EffectiveStatus.Failed : EffectiveStatus.Active;
        }
        // status == Status.Completed
        return block.timestamp >= deadline ? EffectiveStatus.Completed : EffectiveStatus.Reached;
    }

    function getGoalInfo()
        external
        view
        returns (
            string memory _title,
            uint256 _targetAmount,
            uint256 _currentAmount,
            uint256 _deadline,
            address _owner,
            Status _status,
            EffectiveStatus _effectiveStatus
        )
    {
        return (title, targetAmount, currentAmount, deadline, owner, status, getEffectiveStatus());
    }
}