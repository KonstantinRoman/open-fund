// SPDX-License-Identifier: MIT

pragma solidity ^0.8.34;

import "forge-std/Test.sol";
import "../src/Factory.sol";
import "../src/Goal.sol";

abstract contract Base is Test {
	Factory factory;

	address alice = makeAddr("alice");
	address bob = makeAddr("bob");
	address carol = makeAddr("carol");

	uint256 constant TARGET = 1 ether;
	uint256 deadline;

	event GoalCreated(
		address indexed goal,
		address indexed owner,
		uint256 targetAmount,
		uint256 deadline
	);
	event Deposited(address indexed contributor, uint256 amount);
	event Withdrawn(address indexed owner, uint256 amount);
	event Refunded(address indexed contributor, uint256 amount);

	function setUp() public {
		vm.deal(alice, 100 ether);
		vm.deal(bob, 100 ether);
		vm.deal(carol, 100 ether);

		factory = new Factory();
		deadline = block.timestamp + 1 hours;
	}

	function _createGoal(address owner, string memory title) internal returns (Goal){
		return _createGoalWith(owner, title,TARGET, deadline);
	}

	function _createGoalWith(
		address owner,
		string memory title,
		uint256 target,
		uint256 dl
	) internal returns (Goal){
		vm.prank(owner);
		address addr = factory.createGoal(title,target, dl);
		return Goal(payable(addr));
	}

	function _deposit(Goal g, address from, uint256 amount) internal {
		vm.prank(from);
		g.deposit{value: amount}();
	}

	function _status(Goal g) internal view returns(uint256) {
		return uint256(g.status());
	}

	function _effStatus(Goal g) internal view returns(uint256) {
		return uint256(g.getEffectiveStatus());
	}

	

	

}
