import { render, screen } from '@testing-library/react';
import Home from '@/app/page';
import { prisma } from '@/lib/db';

// Mock Prisma Client
jest.mock('@/lib/db', () => ({
  prisma: {
    book: {
      findMany: jest.fn(),
      count: jest.fn(),
    },
    $queryRaw: jest.fn(),
    $disconnect: jest.fn(),
  },
}));

// Mock next/navigation
jest.mock('next/navigation', () => ({
  useRouter: () => ({
    push: jest.fn(),
  }),
  useSearchParams: () => ({
    get: jest.fn(),
  }),
  usePathname: () => '/books',
}));

// Mock components
jest.mock('@/components/BookGrid', () => {
  return function MockBookGrid({ books }: { books: any[] }) {
    return (
      <div data-testid="book-grid">
        {books.map((book) => (
          <div key={book.id} data-testid="book-item">
            {book.title}
          </div>
        ))}
      </div>
    );
  };
});

jest.mock('@/components/SearchBar', () => {
  return function MockSearchBar() {
    return <div data-testid="search-bar">Search</div>;
  };
});

jest.mock('@/components/SortDropdown', () => {
  return function MockSortDropdown() {
    return <div data-testid="sort-dropdown">Sort</div>;
  };
});

jest.mock('@/components/Pagination', () => {
  return function MockPagination() {
    return <div data-testid="pagination">Pagination</div>;
  };
});

jest.mock('@/components/ContinueListening', () => {
  return function MockContinueListening() {
    return <div data-testid="continue-listening">Continue Listening</div>;
  };
});

jest.mock('@/components/ContinueListeningButton', () => {
  return function MockContinueListeningButton() {
    return <div data-testid="continue-listening-button">Continue Listening Button</div>;
  };
});

describe('Home Page', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('renders home page with books from database', async () => {
    const mockBooks = [
      {
        id: '1',
        asin: 'B001',
        title: 'Test Book 1',
        publisherSummary: 'Summary 1',
        runtimeMinutes: 300,
        releaseDate: new Date('2024-01-01'),
        publisher: 'Test Publisher',
        coverUrl: '/cover1.jpg',
        audioUrl: '/audio1.m4b',
        createdAt: new Date(),
        updatedAt: new Date(),
        description: null,
        metadata: null,
        authors: [{ author: { id: 'a1', name: 'Author 1', asin: 'AUTH1', createdAt: new Date() } }],
        narrators: [
          { narrator: { id: 'n1', name: 'Narrator 1', asin: 'NARR1', createdAt: new Date() } },
        ],
        series: [],
        categories: [],
      },
      {
        id: '2',
        asin: 'B002',
        title: 'Test Book 2',
        publisherSummary: 'Summary 2',
        runtimeMinutes: 400,
        releaseDate: new Date('2024-02-01'),
        publisher: 'Test Publisher',
        coverUrl: '/cover2.jpg',
        audioUrl: '/audio2.m4b',
        createdAt: new Date(),
        updatedAt: new Date(),
        description: null,
        metadata: null,
        authors: [{ author: { id: 'a2', name: 'Author 2', asin: 'AUTH2', createdAt: new Date() } }],
        narrators: [
          { narrator: { id: 'n2', name: 'Narrator 2', asin: 'NARR2', createdAt: new Date() } },
        ],
        series: [],
        categories: [],
      },
    ];

    (prisma.book.findMany as jest.Mock).mockResolvedValue(mockBooks);
    (prisma.book.count as jest.Mock).mockResolvedValue(2);

    const searchParams = Promise.resolve({ page: '1' });
    const page = await Home({ searchParams });
    const { container } = render(page);

    expect(prisma.book.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        skip: 0,
        take: 20,
        include: expect.objectContaining({
          authors: expect.any(Object),
          narrators: expect.any(Object),
          series: expect.any(Object),
        }),
        orderBy: [{ title: 'asc' }, { id: 'asc' }],
      })
    );

    expect(prisma.book.count).toHaveBeenCalled();
    expect(screen.getByText('Test Book 1')).toBeInTheDocument();
    expect(screen.getByText('Test Book 2')).toBeInTheDocument();
  });

  it('handles pagination parameters', async () => {
    const mockBooks = [
      {
        id: '21',
        asin: 'B021',
        title: 'Page 2 Book',
        publisherSummary: 'Summary',
        runtimeMinutes: 300,
        releaseDate: new Date('2024-01-01'),
        publisher: 'Test Publisher',
        coverUrl: '/cover.jpg',
        audioUrl: '/audio.m4b',
        createdAt: new Date(),
        updatedAt: new Date(),
        description: null,
        metadata: null,
        authors: [{ author: { id: 'a1', name: 'Author', asin: 'AUTH1', createdAt: new Date() } }],
        narrators: [
          { narrator: { id: 'n1', name: 'Narrator', asin: 'NARR1', createdAt: new Date() } },
        ],
        series: [],
        categories: [],
      },
    ];

    (prisma.book.findMany as jest.Mock).mockResolvedValue(mockBooks);
    (prisma.book.count as jest.Mock).mockResolvedValue(30);

    const searchParams = Promise.resolve({ page: '2' });
    const page = await Home({ searchParams });
    render(page);

    // Should skip first 20 books (page 2)
    expect(prisma.book.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        skip: 20,
        take: 20,
      })
    );
  });

  it('handles sort parameter for title', async () => {
    (prisma.book.findMany as jest.Mock).mockResolvedValue([]);
    (prisma.book.count as jest.Mock).mockResolvedValue(0);

    const searchParams = Promise.resolve({ page: '1', sort: 'title' });
    const page = await Home({ searchParams });
    render(page);

    expect(prisma.book.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        orderBy: [{ title: 'asc' }, { id: 'asc' }],
      })
    );
  });

  it.each(['author', 'narrator', 'series'])('renders page two in global %s order', async (sort) => {
    // The page of ranked IDs comes back first. The relation lookup for those
    // IDs has no ordering guarantee and can return them in the opposite order.
    const ids = ['b', 'a'];
    (prisma.$queryRaw as jest.Mock).mockResolvedValue(ids.map((id) => ({ id })));
    (prisma.book.findMany as jest.Mock).mockResolvedValue(
      ['a', 'b'].map((id) => ({
        id,
        title: id,
        authors: [],
        narrators: [],
        series: [],
        categories: [],
      }))
    );
    (prisma.book.count as jest.Mock).mockResolvedValue(22);

    render(await Home({ searchParams: Promise.resolve({ page: '2', sort }) }));

    expect(prisma.$queryRaw).toHaveBeenCalledWith(expect.anything(), expect.anything(), 20, 20);
    expect(prisma.book.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { hiddenAt: null, id: { in: ids } },
      })
    );
    expect(screen.getAllByTestId('book-item').map((el) => el.textContent)).toEqual(ids);
  });

  it('displays total book count', async () => {
    (prisma.book.findMany as jest.Mock).mockResolvedValue([]);
    (prisma.book.count as jest.Mock).mockResolvedValue(42);

    const searchParams = Promise.resolve({ page: '1' });
    const page = await Home({ searchParams });
    render(page);

    expect(screen.getByText(/42 books/i)).toBeInTheDocument();
  });

  it('renders browse navigation links', async () => {
    (prisma.book.findMany as jest.Mock).mockResolvedValue([]);
    (prisma.book.count as jest.Mock).mockResolvedValue(0);

    const searchParams = Promise.resolve({ page: '1' });
    const page = await Home({ searchParams });
    render(page);

    expect(screen.getByText('Browse Authors')).toBeInTheDocument();
    expect(screen.getByText('Browse Narrators')).toBeInTheDocument();
    expect(screen.getByText('Browse Series')).toBeInTheDocument();
    expect(screen.getByText('Browse Categories')).toBeInTheDocument();
  });

  it('renders search bar and sort dropdown', async () => {
    (prisma.book.findMany as jest.Mock).mockResolvedValue([]);
    (prisma.book.count as jest.Mock).mockResolvedValue(0);

    const searchParams = Promise.resolve({ page: '1' });
    const page = await Home({ searchParams });
    render(page);

    expect(screen.getByTestId('search-bar')).toBeInTheDocument();
    expect(screen.getByTestId('sort-dropdown')).toBeInTheDocument();
  });
});
