// SPDX-License-Identifier: MIT
pragma solidity ^0.8.34;

import "forge-std/Test.sol";
import "../src/Factory.sol";
import "../src/Goal.sol";

contract CrowdfundingTest is Test {
    Factory factory;

    address alice = makeAddr("alice");
    address bob = makeAddr("bob");
    address carol = makeAddr("carol");

    uint256 constant TARGET = 1 ether;
    uint256 deadline;

    // Локальные зеркала событий — для vm.expectEmit.
    // Сигнатуры должны ТОЧНО совпадать с событиями в контрактах.
    event GoalCreated(address indexed goal, address indexed owner, uint256 targetAmount, uint256 deadline);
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

    // ============================================================
    //                          Helpers
    // ============================================================

    function _createGoal(address owner, string memory title) internal returns (Goal) {
        return _createGoalWith(owner, title, TARGET, deadline);
    }

    function _createGoalWith(
        address owner,
        string memory title,
        uint256 target,
        uint256 dl
    ) internal returns (Goal) {
        vm.prank(owner);
        address addr = factory.createGoal(title, target, dl);
        return Goal(payable(addr));
    }

    function _deposit(Goal g, address from, uint256 amount) internal {
        vm.prank(from);
        g.deposit{value: amount}();
    }

    function _status(Goal g) internal view returns (uint256) {
        return uint256(g.status());
    }

    function _effStatus(Goal g) internal view returns (uint256) {
        return uint256(g.getEffectiveStatus());
    }

    // ============================================================
    //                          Factory
    // ============================================================

    function test_Factory_CreateGoal_AddsToArrays() public {
        vm.prank(alice);
        address goalAddr = factory.createGoal("Test", TARGET, deadline);

        assertEq(factory.goalsCount(), 1);
        address[] memory all = factory.getAllGoals();
        assertEq(all.length, 1);
        assertEq(all[0], goalAddr);

        address[] memory mine = factory.getGoalsByOwner(alice);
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
        assertEq(mine.length, 2);
    }

    function test_Factory_GetActiveGoals_ExcludesCompleted() public {
        Goal g1 = _createGoal(alice, "A");
        Goal g2 = _createGoal(bob, "B");

        _deposit(g1, bob, TARGET); // g1 → Completed

        address[] memory active = factory.getActiveGoals();
        assertEq(active.length, 1);
        assertEq(active[0], address(g2));
    }

    // Документирует текущее поведение: фильтр по storage-статусу,
    // а не по effectiveStatus. Провалившаяся после дедлайна цель
    // всё ещё в списке активных.
    function test_Factory_GetActiveGoals_IncludesStaleAfterDeadline() public {
        Goal g = _createGoal(alice, "Stale");
        vm.warp(deadline + 1);

        address[] memory active = factory.getActiveGoals();
        assertEq(active.length, 1);
        assertEq(active[0], address(g));
    }

    // ============================================================
    //                       Success flow
    // ============================================================

    function test_Deposit_AccumulatesAndMarksCompleted() public {
        Goal g = _createGoal(alice, "Success");

        _deposit(g, bob, 0.6 ether);
        assertEq(g.currentAmount(), 0.6 ether);
        assertEq(_status(g), uint256(Goal.Status.Active));

        _deposit(g, alice, 0.4 ether);
        assertEq(g.currentAmount(), TARGET);
        assertEq(_status(g), uint256(Goal.Status.Completed));
    }

    function test_Withdraw_RevertsBeforeDeadline() public {
        Goal g = _createGoal(alice, "Locked");
        _deposit(g, alice, TARGET);

        vm.prank(alice);
        vm.expectRevert("Deadline not passed");
        g.withdraw();
    }

    function test_Withdraw_SucceedsAfterDeadline() public {
        Goal g = _createGoal(alice, "Win");
        _deposit(g, bob, TARGET);

        vm.warp(deadline + 1);

        uint256 balBefore = alice.balance;
        vm.prank(alice);
        g.withdraw();

        assertEq(_status(g), uint256(Goal.Status.Closed));
        assertEq(g.currentAmount(), 0);
        assertEq(address(g).balance, 0);
        assertEq(alice.balance, balBefore + TARGET);
    }

    function test_Withdraw_RevertsForNonOwner() public {
        Goal g = _createGoal(alice, "OwnerOnly");
        _deposit(g, bob, TARGET);
        vm.warp(deadline + 1);

        vm.prank(bob);
        vm.expectRevert("Not owner");
        g.withdraw();
    }

    function test_Withdraw_RevertsIfNotCompleted() public {
        Goal g = _createGoal(alice, "NotYet");
        _deposit(g, alice, 0.1 ether);
        vm.warp(deadline + 1);

        vm.prank(alice);
        vm.expectRevert("Not completed");
        g.withdraw();
    }

    // ============================================================
    //                       Refund flow
    // ============================================================

    function test_Refund_RevertsBeforeDeadline() public {
        Goal g = _createGoal(alice, "Early");
        _deposit(g, bob, 0.5 ether);

        vm.prank(bob);
        vm.expectRevert("Too early");
        g.refund();
    }

    function test_Refund_ReturnsContribution() public {
        Goal g = _createGoal(alice, "Refundable");
        _deposit(g, bob, 0.6 ether);
        _deposit(g, carol, 0.2 ether);

        vm.warp(deadline + 1);

        uint256 bobBefore = bob.balance;
        vm.prank(bob);
        g.refund();

        assertEq(bob.balance, bobBefore + 0.6 ether);
        assertEq(g.contributions(bob), 0);
        assertEq(g.currentAmount(), 0.2 ether);
    }

    function test_Refund_RevertsOnDoubleRefund() public {
        Goal g = _createGoal(alice, "Double");
        _deposit(g, bob, 0.5 ether);
        vm.warp(deadline + 1);

        vm.prank(bob);
        g.refund();

        vm.prank(bob);
        vm.expectRevert("No contribution");
        g.refund();
    }

    function test_Refund_RevertsIfNoContribution() public {
        Goal g = _createGoal(alice, "NoContrib");
        vm.warp(deadline + 1);

        vm.prank(bob);
        vm.expectRevert("No contribution");
        g.refund();
    }

    function test_Refund_RevertsAfterCompleted() public {
        Goal g = _createGoal(alice, "Completed");
        _deposit(g, bob, TARGET); // → Completed
        vm.warp(deadline + 1);

        vm.prank(bob);
        vm.expectRevert("Not refundable");
        g.refund();
    }

    // ============================================================
    //                          Guards
    // ============================================================

    function test_Deposit_RevertsAfterDeadline() public {
        Goal g = _createGoal(alice, "Late");
        vm.warp(deadline + 1);

        vm.prank(bob);
        vm.expectRevert("Deadline passed");
        g.deposit{value: 0.1 ether}();
    }

    function test_Deposit_RevertsAfterCompleted() public {
        Goal g = _createGoal(alice, "Full");
        _deposit(g, bob, TARGET);

        vm.prank(bob);
        vm.expectRevert("Not active");
        g.deposit{value: 0.1 ether}();
    }

    function test_Deposit_RevertsOnZero() public {
        Goal g = _createGoal(alice, "Zero");

        vm.prank(bob);
        vm.expectRevert("Zero deposit");
        g.deposit{value: 0}();
    }

    function test_CreateGoal_RevertsWithPastDeadline() public {
        vm.prank(alice);
        vm.expectRevert("Deadline in past");
        factory.createGoal("Past", TARGET, block.timestamp - 1);
    }

    function test_CreateGoal_RevertsWithZeroTarget() public {
        vm.prank(alice);
        vm.expectRevert("Target must be > 0");
        factory.createGoal("ZeroTarget", 0, deadline);
    }

    function test_Withdraw_RevertsOnSecondWithdraw() public {
        Goal g = _createGoal(alice, "Closed");
        _deposit(g, bob, TARGET);
        vm.warp(deadline + 1);

        vm.prank(alice);
        g.withdraw();

        vm.prank(alice);
        vm.expectRevert("Not completed");
        g.withdraw();
    }

    // ============================================================
    //                       EffectiveStatus
    // ============================================================

    function test_EffectiveStatus_Active() public {
        Goal g = _createGoal(alice, "Active");
        assertEq(_effStatus(g), uint256(Goal.EffectiveStatus.Active));
    }

    function test_EffectiveStatus_FailedAfterDeadlineIfNotCompleted() public {
        Goal g = _createGoal(alice, "Stale");
        _deposit(g, bob, 0.5 ether);
        vm.warp(deadline + 1);

        // storage всё ещё Active — никто не вызывал функций
        assertEq(_status(g), uint256(Goal.Status.Active));
        // но effectiveStatus уже Failed
        assertEq(_effStatus(g), uint256(Goal.EffectiveStatus.Failed));
    }

    function test_EffectiveStatus_ReachedBeforeDeadlineAfterCompleted() public {
        Goal g = _createGoal(alice, "Reached");
        _deposit(g, bob, TARGET); // → Completed

        assertEq(_effStatus(g), uint256(Goal.EffectiveStatus.Reached));
    }

    function test_EffectiveStatus_CompletedAfterDeadline() public {
        Goal g = _createGoal(alice, "Done");
        _deposit(g, bob, TARGET);
        vm.warp(deadline + 1);

        assertEq(_effStatus(g), uint256(Goal.EffectiveStatus.Completed));
    }

    function test_EffectiveStatus_ClosedAfterWithdraw() public {
        Goal g = _createGoal(alice, "Closed");
        _deposit(g, bob, TARGET);
        vm.warp(deadline + 1);

        vm.prank(alice);
        g.withdraw();

        assertEq(_effStatus(g), uint256(Goal.EffectiveStatus.Closed));
    }

    // ============================================================
    //                       getGoalInfo
    // ============================================================

    function test_GetGoalInfo_ReturnsAllFields() public {
        Goal g = _createGoal(alice, "Info");
        _deposit(g, bob, TARGET); // → Completed, дедлайн ещё не прошёл

        (
            string memory title_,
            uint256 targetAmount_,
            uint256 currentAmount_,
            uint256 deadline_,
            address owner_,
            Goal.Status status_,
            Goal.EffectiveStatus eff_
        ) = g.getGoalInfo();

        assertEq(title_, "Info");
        assertEq(targetAmount_, TARGET);
        assertEq(currentAmount_, TARGET);
        assertEq(deadline_, deadline);
        assertEq(owner_, alice);
        assertEq(uint256(status_), uint256(Goal.Status.Completed));
        assertEq(uint256(eff_), uint256(Goal.EffectiveStatus.Reached));

        // после дедлайна effective меняется на Completed
        vm.warp(deadline + 1);
        assertEq(_effStatus(g), uint256(Goal.EffectiveStatus.Completed));
    }

    // ============================================================
    //                         Events
    // ============================================================

    function test_Events_GoalCreated() public {
        // Адрес нового Goal = computeCreateAddress(factory, nonce).
        // После деплоя фабрики nonce = 1, первый createGoal → nonce 1.
        address expected = vm.computeCreateAddress(
            address(factory),
            vm.getNonce(address(factory))
        );

        vm.expectEmit(true, true, false, true, address(factory));
        emit GoalCreated(expected, alice, TARGET, deadline);

        vm.prank(alice);
        factory.createGoal("E", TARGET, deadline);
    }

    function test_Events_Deposited() public {
        Goal g = _createGoal(alice, "E");

        vm.expectEmit(true, false, false, true, address(g));
        emit Deposited(bob, 0.5 ether);

        _deposit(g, bob, 0.5 ether);
    }

    function test_Events_Withdrawn() public {
        Goal g = _createGoal(alice, "E");
        _deposit(g, bob, TARGET);
        vm.warp(deadline + 1);

        vm.expectEmit(true, false, false, true, address(g));
        emit Withdrawn(alice, TARGET);

        vm.prank(alice);
        g.withdraw();
    }

    function test_Events_Refunded() public {
        Goal g = _createGoal(alice, "E");
        _deposit(g, bob, 0.5 ether);
        vm.warp(deadline + 1);

        vm.expectEmit(true, false, false, true, address(g));
        emit Refunded(bob, 0.5 ether);

        vm.prank(bob);
        g.refund();
    }
}