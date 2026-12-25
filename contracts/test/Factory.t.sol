// SPDX-License-Identifier: MIT

pragma solidity ^0.8.34;

import "./Base.t.sol";
import "../src/Factory.sol";

contract FactoryTest is Base{
	
	function test_Factory_CreateGoal_AddsToArrays() public {
		vm.prank(alice);
		address goalAddr = factory.createGoal("Test", TARGET, deadline);

		assertEq(factory.goalsCount(), 1);
		address[] memory all = factory.getAllGoals();
		assertEq(all.length, 1);
		assertEq(all[0], goalAddr);

		address[] memory mine = factory.getActiveGoals();
		assertEq(mine.length, 1);
		assertEq(mine[0], goalAddr);
	}

	function test_Factory_CreateGoal_MultipleGoals_BySameOwner() public {
		vm.startPrank(alice);
		factory.createGoal("A", TARGET, deadline);
		factory.createGoal("B", TARGET, deadline);
		vm.stopPrank();

		assertEq(factory.goalsCount(), 2);
		address[] memory mine = factory.getGoalsByOwner(alice);
		assertEq(mine.length,2);
	}

	function test_Factory_GetActiveGoals_ExcludesCompleted() public {
		Goal g1 = _createGoal(alice , "A");
		Goal g2 = _createGoal(alice, "B");

		_deposit(g1, bob, TARGET);

		address[] memory active = factory.getActiveGoals();
		assertEq(active.length, 1);
		assertEq(active[0], address(g2));
	}

	function test_Factory_GetActiveGoals_IncludesStaleAfterDeadline() public {
		Goal g = _createGoal(alice, "Stale");
		vm.warp(deadline + 1);

		address[] memory active = factory.getActiveGoals();
		assertEq(active.length, 1);
		assertEq(active[0], address(g));
	}
}