//SPDX-License-Identifier: MIT
pragma solidity ^0.8.34;

import "./Goal.sol";

contract Factory {
    address[] public allGoals;
    mapping(address => address[]) public goalsByOwner;

    event GoalCreated(
        address indexed goal,
        address indexed owner,
        uint256 targetAmount,
        uint256 deadline
    );

    function createGoal(
        string calldata _title,
        uint256 _targetAmount,
        uint256 _deadline
    ) external returns (address) {
        Goal goal = new Goal(_title, _targetAmount, _deadline, msg.sender);
        address addr = address(goal);

        allGoals.push(addr);
        goalsByOwner[msg.sender].push(addr);

        emit GoalCreated(addr, msg.sender, _targetAmount, _deadline);
        return addr;
    }

    function getAllGoals() external view returns (address[] memory) {
        return allGoals;
    }

    function getGoalsByOwner(address _owner) external view returns (address[] memory) {
        return goalsByOwner[_owner];
    }

    function getActiveGoals() external view returns (address[] memory) {
        address[] memory temp = new address[](allGoals.length);
        uint256 count;

        for (uint256 i; i < allGoals.length; i++) {
            if (Goal(allGoals[i]).getEffectiveStatus() == Goal.EffectiveStatus.Active) {
                temp[count] = allGoals[i];
                count++;
            }
        }

        address[] memory result = new address[](count);
        for (uint256 i; i < count; i++) {
            result[i] = temp[i];
        }
        return result;
    }

    function goalsCount() external view returns (uint256) {
        return allGoals.length;
    }
}