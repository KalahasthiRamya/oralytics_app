import 'package:flutter/material.dart';

class AlcoholRecipesScreen extends StatefulWidget {
  const AlcoholRecipesScreen({super.key});

  @override
  State<AlcoholRecipesScreen> createState() => _AlcoholRecipesScreenState();
}

class _AlcoholRecipesScreenState extends State<AlcoholRecipesScreen> {
  final PageController _pageController = PageController(viewportFraction: 0.85);
  int _currentPage = 0;
  
  final List<Map<String, dynamic>> _recipes = [
    {
      'title': 'Minty Cucumber Spritz',
      'subtitle': 'Hydrating and perfect for fresh breath.',
      'ingredients': ['1/2 cup sparkling water', '1/4 cucumber, sliced', 'Fresh mint leaves', 'Squeeze of lime'],
      'color': Colors.green,
      'isFavorite': false,
    },
    {
      'title': 'Berry Ginger Fizz',
      'subtitle': 'A spicy kick with antioxidant-rich berries.',
      'ingredients': ['1/2 cup ginger kombucha', 'Muddled raspberries', 'Ice cubes', 'Lemon wedge'],
      'color': Colors.redAccent,
      'isFavorite': false,
    },
    {
      'title': 'Coconut Lime Cooler',
      'subtitle': 'Tropical and soothing for dry mouth.',
      'ingredients': ['1/2 cup coconut water', 'Sparkling water', 'Lime juice', 'Pinch of sea salt'],
      'color': Colors.lightBlue,
      'isFavorite': false,
    },
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _toggleFavorite(int index) {
    setState(() {
      _recipes[index]['isFavorite'] = !_recipes[index]['isFavorite'];
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Healthy Mocktails'),
        elevation: 0,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Text(
              'Swipe to discover delicious alcohol-free alternatives that protect your enamel.',
              style: theme.textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
          ),
          
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              onPageChanged: (int page) {
                setState(() {
                  _currentPage = page;
                });
              },
              itemCount: _recipes.length,
              itemBuilder: (context, index) {
                final recipe = _recipes[index];
                
                return AnimatedBuilder(
                  animation: _pageController,
                  builder: (context, child) {
                    double value = 1.0;
                    if (_pageController.position.haveDimensions) {
                      value = _pageController.page! - index;
                      value = (1 - (value.abs() * 0.15)).clamp(0.0, 1.0);
                    }
                    return Center(
                      child: SizedBox(
                        height: Curves.easeOut.transform(value) * 600,
                        width: Curves.easeOut.transform(value) * 400,
                        child: child,
                      ),
                    );
                  },
                  child: _buildRecipeCard(theme, index, recipe),
                );
              },
            ),
          ),
          
          // Pagination dots
          Padding(
            padding: const EdgeInsets.only(bottom: 48.0, top: 16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _recipes.length,
                (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.symmetric(horizontal: 6.0),
                  height: 12.0,
                  width: _currentPage == index ? 32.0 : 12.0,
                  decoration: BoxDecoration(
                    color: _currentPage == index ? theme.colorScheme.primary : theme.colorScheme.primary.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(6.0),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecipeCard(ThemeData theme, int index, Map<String, dynamic> recipe) {
    return Card(
      elevation: 8,
      margin: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 16.0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: LinearGradient(
            colors: [recipe['color'].withOpacity(0.05), recipe['color'].withOpacity(0.2)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: recipe['color'].withOpacity(0.3), blurRadius: 12, spreadRadius: 2),
                      ],
                    ),
                    child: Icon(Icons.local_drink, color: recipe['color'], size: 36),
                  ),
                  GestureDetector(
                    onTap: () => _toggleFavorite(index),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (child, animation) => ScaleTransition(
                        scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut), 
                        child: child,
                      ),
                      child: Icon(
                        recipe['isFavorite'] ? Icons.favorite : Icons.favorite_border,
                        key: ValueKey<bool>(recipe['isFavorite']),
                        color: recipe['isFavorite'] ? Colors.red : theme.colorScheme.onSurface.withOpacity(0.3),
                        size: 40,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(recipe['title'], style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(recipe['subtitle'], style: theme.textTheme.titleMedium?.copyWith(fontStyle: FontStyle.italic)),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24.0),
                child: Divider(thickness: 2),
              ),
              Text('Ingredients', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: recipe['ingredients'].length,
                  itemBuilder: (context, i) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle, color: recipe['color'], size: 24),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              recipe['ingredients'][i],
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
